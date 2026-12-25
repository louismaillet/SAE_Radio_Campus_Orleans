// Edge Function Supabase : les notifications push des gérants.
// Appelée par l'espace gérant de l'appli. Chaque demande contient { utilisateur, motDePasse } et :
//   - { radioId, titre, texte } : envoyer une notification.
//       radioId = slug de ma radio : elle part à mes auditeurs.
//       radioId = "national" : elle part à mes auditeurs et elle est proposée aux autres radios.
//   - { action: "lister" } : les notifications proposées par les autres radios, avec ma réponse.
//   - { action: "decider", notificationId, autorisee } : ma réponse. Si j'autorise, elle part à mes auditeurs.
//
// Les droits sont vérifiés ici avec la même fonction que la page de connexion
// (radio_du_gerant, voir gerants.sql) : un gérant n'écrit jamais aux auditeurs d'une autre radio.
//
// Tables : notifications.sql puis notifications_autorisations.sql.
// Secret à créer (Dashboard > Edge Functions > Secrets) :
//   FIREBASE_SERVICE_ACCOUNT = contenu du fichier JSON du compte de service Firebase.

import { createClient } from "npm:@supabase/supabase-js@2";
import { JWT } from "npm:google-auth-library@9";

// Pour la version web de l'appli : sans ces en-têtes, il bloque la réponse.
const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

// Réponse JSON avec un code HTTP.
function reponse(code: number, contenu: object) {
  return new Response(JSON.stringify(contenu), {
    status: code,
    headers: { ...CORS, "Content-Type": "application/json" },
  });
}

// Envoi par Firebase aux auditeurs d'une radio : leurs téléphones sont abonnés
// au topic "radio_<slug>" (NotificationService dans l'app). Lance une erreur si l'envoi échoue.
async function envoyerAuxAuditeurs(slug: string, titre: string, texte: string) {
  const compte = JSON.parse(Deno.env.get("FIREBASE_SERVICE_ACCOUNT")!);
  const google = new JWT({
    email: compte.client_email,
    key: compte.private_key,
    scopes: ["https://www.googleapis.com/auth/firebase.messaging"],
  });
  const { access_token } = await google.authorize();
  const envoi = await fetch(
    `https://fcm.googleapis.com/v1/projects/${compte.project_id}/messages:send`,
    {
      method: "POST",
      headers: {
        "Authorization": "Bearer " + access_token,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        message: { topic: "radio_" + slug, notification: { title: titre, body: texte } },
      }),
    },
  );
  if (!envoi.ok) {
    throw new Error(await envoi.text());
  }
}

async function traiter(req: Request) {
  const demande = await req.json();
  const { utilisateur, motDePasse } = demande;
  if (!utilisateur || !motDePasse) {
    return reponse(400, { erreur: "Il manque une information." });
  }

  // Client avec la clé secrète : il peut lire et écrire dans les tables.
  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );

  // Qui demande ? La fonction renvoie le slug de la radio du gérant, ou rien si les identifiants sont faux.
  const { data: maRadio, error: erreurConnexion } = await supabase.rpc("radio_du_gerant", {
    p_utilisateur: utilisateur,
    p_mot_de_passe: motDePasse,
  });
  if (erreurConnexion) throw erreurConnexion;
  if (!maRadio) {
    return reponse(401, { erreur: "Identifiants incorrects." });
  }

  if (demande.action === "lister") {
    // Les 50 dernières notifications proposées par les autres radios, avec la réponse de ma radio.
    const { data, error } = await supabase
      .from("notifications")
      .select("id, radio_auteur, titre, texte, envoyee_le, decisions_notifications(autorisee)")
      .eq("radio_id", "national")
      .not("radio_auteur", "is", null)
      .neq("radio_auteur", maRadio)
      .eq("decisions_notifications.radio_id", maRadio)
      .order("envoyee_le", { ascending: false })
      .limit(50);
    if (error) throw error;
    const notifications = data.map(({ decisions_notifications, ...n }) => ({
      ...n,
      autorisee: decisions_notifications[0]?.autorisee ?? null,
    }));
    return reponse(200, { notifications });
  }

  if (demande.action === "decider") {
    const { notificationId, autorisee } = demande;
    if (!Number.isInteger(notificationId) || typeof autorisee !== "boolean") {
      return reponse(400, { erreur: "Il manque une information." });
    }
    const { data: notification, error } = await supabase
      .from("notifications")
      .select("titre, texte")
      .eq("id", notificationId)
      .eq("radio_id", "national")
      .not("radio_auteur", "is", null)
      .neq("radio_auteur", maRadio)
      .maybeSingle();
    if (error) throw error;
    if (!notification) {
      return reponse(404, { erreur: "Cette notification n'existe plus." });
    }

    // On enregistre la réponse avant d'envoyer : deux clics en même temps n'envoient qu'une fois.
    const { error: erreurReponse } = await supabase.from("decisions_notifications").insert({
      notification_id: notificationId,
      radio_id: maRadio,
      autorisee,
      auteur: utilisateur,
    });
    if (erreurReponse?.code === "23505") {
      return reponse(409, { erreur: "Ta radio a déjà répondu à cette notification." });
    }
    if (erreurReponse) throw erreurReponse;

    if (autorisee) {
      try {
        await envoyerAuxAuditeurs(maRadio, notification.titre, notification.texte);
      } catch (e) {
        // Rien n'est parti : on efface la réponse pour pouvoir réessayer.
        console.error(e);
        await supabase.from("decisions_notifications").delete()
          .eq("notification_id", notificationId).eq("radio_id", maRadio);
        return reponse(502, { erreur: "Firebase a refusé l'envoi. Réessaie." });
      }
    }
    return reponse(200, { ok: true });
  }

  // Envoyer une notification.
  const { radioId, titre, texte } = demande;
  if (!radioId || typeof titre !== "string" || typeof texte !== "string" || !titre || !texte) {
    return reponse(400, { erreur: "Il manque une information." });
  }
  if (titre.length > 100 || texte.length > 500) {
    return reponse(400, { erreur: "Titre (100) ou texte (500 caractères) trop long." });
  }
  if (radioId !== "national" && radioId !== maRadio) {
    return reponse(403, { erreur: "Tu ne gères pas cette radio." });
  }
  const { data: trace, error } = await supabase.from("notifications").insert({
    radio_id: radioId,
    radio_auteur: maRadio,
    titre,
    texte,
    auteur: utilisateur,
  }).select("id").single();
  if (error) throw error;
  try {
    await envoyerAuxAuditeurs(maRadio, titre, texte);
  } catch (e) {
    // Rien n'est parti : on efface la trace, sinon un nouvel essai la proposerait deux fois.
    console.error(e);
    await supabase.from("notifications").delete().eq("id", trace.id);
    return reponse(502, { erreur: "Firebase a refusé l'envoi. Réessaie." });
  }
  return reponse(200, { ok: true });
}

Deno.serve(async (req) => {
  // Question préalable du navigateur (CORS).
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: CORS });
  }
  try {
    return await traiter(req);
  } catch (e) {
    console.error(e);
    return reponse(500, { erreur: "Erreur du serveur, réessaie plus tard." });
  }
});
