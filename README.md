# Radio Campus : application mobile hybride, analyse et conception

30 novembre 2026 · Louis Maillet

## Contexte et objectifs

Radio Campus Orléans propose de construire une application mobile qui rassemble les radios du réseau Radio Campus et laisse chaque auditeur choisir la sienne. Le projet sert de preuve de concept devant le conseil d'administration de Radio Campus France, qui votera ensuite son intégration aux futures évolutions des outils numériques du réseau.

**Contexte.** Radio Campus Orléans fait partie de Radio Campus France, avec 28 autres radios universitaires réparties sur le territoire. Elle participe à la réflexion et au déploiement d'outils numériques pour diffuser la culture Radio Campus en France et en francophonie. À l'automne, une nouvelle version du Desk, l'intranet de partage de programmes des radios, devient le noyau de la base de données du site public radiocampus.fr. Cette base commune permet de construire autant d'interfaces que souhaité. Les radios ne disposent pas toutes des mêmes moyens pour développer leurs outils numériques : l'application leur offre une solution commune.

**Objectifs du projet.**

- Laisser chaque utilisateur sélectionner l'univers de la radio campus locale qu'il souhaite vivre.
- Afficher, au choix administrable par chaque radio, ses contenus (audios, émissions, flux live, agenda et infos issus des flux RSS du Desk et de radiocampus.fr) ou son site internet.
- Envoyer des notifications sur des canaux séparés, pour que l'utilisateur reçoive uniquement celles de ses radios favorites.
- Mettre à jour l'icône du lanceur sur l'écran d'accueil avec le logo de la radio sélectionnée.
- Présenter une preuve de concept au conseil d'administration de Radio Campus France.

## Analyse : le quoi

L'application répond à trois acteurs : l'auditeur qui cherche sa radio, le gérant qui administre la présence de sa radio, et Radio Campus France qui valide la preuve de concept.

### Acteurs et besoins

| Acteur | Rôle | Besoins |
| --- | --- | --- |
| Auditeur | Écoute une radio du réseau | Trouver sa radio, écouter le direct, lire ses contenus, recevoir ses notifications |
| Gérant de radio | Administre sa radio dans l'application | Choisir entre version appli et site web, régler logo et couleur, gérer le flux direct, composer sa page, notifier ses auditeurs |
| Radio Campus France | Pilote le réseau et le Desk | Une preuve de concept qui s'appuie sur la base de données commune |

### Fonctionnalités

| Réf. | Fonctionnalité | Acteur |
| --- | --- | --- |
| F1 | Choisir sa ville sur une carte, avec géolocalisation et raccourcis pour l'outre-mer et l'étranger | Auditeur |
| F2 | Parcourir la liste des radios du réseau avec recherche par nom ou par ville | Auditeur |
| F3 | Définir une radio par défaut, ouverte directement au lancement suivant, ou l'écouter une seule fois | Auditeur |
| F4 | Consulter la page d'une radio sans site : direct, à propos, infos, modules de contenu | Auditeur |
| F5 | Consulter le site d'une radio avec site, ouvert dans l'application sous un bandeau avec le direct | Auditeur |
| F6 | Recevoir les notifications de la radio choisie | Auditeur |
| F7 | Se connecter à l'espace gérant | Gérant |
| F8 | Suivre un tableau de bord : podcasts, émissions, état du direct, derniers épisodes, aperçu de la page | Gérant |
| F9 | Choisir l'affichage (version appli ou site web), régler logo et couleur de la page | Gérant |
| F10 | Composer sa page avec des modules réordonnables | Gérant |
| F11 | Consulter, tester et modifier le flux du direct | Gérant |
| F12 | Envoyer une notification aux auditeurs de sa radio | Gérant |

### Cas d'utilisation

| Réf. | Cas | Acteur | Scénario nominal | Résultat |
| --- | --- | --- | --- | --- |
| CU1 | Choisir sa radio | Auditeur | Ouvre l'application, repère sa ville sur la carte ou utilise sa position, appuie sur la ville | Fiche de la radio avec les boutons « Juste écouter » et « Radio par défaut » |
| CU2 | Retrouver une radio | Auditeur | Ouvre Explorer, saisit un nom ou une ville | Liste filtrée des radios du réseau |
| CU3 | Écouter le direct | Auditeur | Ouvre la page d'une radio, appuie sur « Écouter en direct » | Le flux du direct démarre |
| CU4 | Reprendre sa radio | Auditeur | Relance l'application après avoir défini une radio par défaut | La radio s'ouvre directement |
| CU5 | Consulter le site d'une radio | Auditeur | Ouvre une radio dont le gérant a choisi « Mon site web » | Le site s'affiche sous un bandeau avec le direct |
| CU6 | Configurer l'affichage | Gérant | Se connecte, ouvre Apparence, choisit version appli ou site web, renseigne l'adresse du site, le logo et la couleur | La page publique de la radio suit ces réglages |
| CU7 | Composer sa page | Gérant | Ouvre Ma page, ajoute, réordonne, règle ou supprime des modules | La page de la radio affiche les modules dans cet ordre |
| CU8 | Vérifier le direct | Gérant | Ouvre Flux, lance « Tester l'écoute », modifie l'adresse si besoin | Le flux du direct est validé |
| CU9 | Notifier ses auditeurs | Gérant | Ouvre Notifs, saisit un titre et un message, appuie sur « Envoyer » | La notification part vers les utilisateurs qui ont choisi la radio |

*Schéma : cas d'utilisation, 2 acteurs, 9 cas. L'auditeur couvre cinq cas d'usage et le gérant quatre.*

### Contraintes

- Les données des radios, émissions, podcasts, articles, thèmes et coordonnées viennent de l'API de Radio Campus, accessible avec une clé d'accès.
- Le choix de la radio par défaut reste dans le cache local de l'application, sans compte pour l'auditeur.
- Les radios n'ont pas toutes un site web : l'application doit servir les deux cas.
- La base de données des radios et des gérants doit tourner sur une infrastructure que l'équipe peut héberger.

### Exigences non fonctionnelles

- **Hybride.** L'application existe en version native et en version web.
- **Sans compte pour l'auditeur.** Le choix de la radio par défaut reste sur l'appareil, dans le cache local.
- **Accès protégé.** L'espace gérant demande un nom d'utilisateur et un mot de passe. L'accès à l'API passe par une clé.
- **Contenus à jour sans ressaisie.** Les données viennent de l'API, le gérant n'ajoute que ses réglages d'affichage.
- **Limites de saisie.** Titre de notification : 100 caractères. Message : 500 caractères. Logo : PNG ou JPG, 1 Mo maximum.
- **Lisibilité.** Interface sombre, couleur de page extraite du logo de la radio.
- **Couverture du réseau.** Les radios hors métropole et à l'étranger restent accessibles par des raccourcis.

## Démarche du projet

Le projet a avancé par couches successives : d'abord l'état des lieux des radios, puis une application simple, puis les services qui la rendent administrable et capable de notifier.

1. **État des lieux des radios.** L'équipe a recensé les radios avec ou sans site web, et leurs flux RSS.
2. **Première application.** Une petite application Flutter, volontairement simple.
3. **Base de données Supabase.** Ajout d'une base Supabase avec les informations de base de toutes les radios, les comptes des gérants et la relation entre une radio et son gérant.
4. **Notifications Firebase.** Ajout de Firebase Cloud Messaging (FCM) pour envoyer des notifications aux utilisateurs qui ont choisi une radio.
5. **Passage à PostgreSQL.** Supabase n'était pas hébergé chez l'équipe et sa mise en place restait complexe : la base tourne finalement sur PostgreSQL.
6. **Accès à l'API.** En parallèle, l'équipe a récupéré une clé d'API donnant accès à l'ensemble des données, puis décodé tous les endpoints.
7. **Espace gérant.** Développement de la partie administration : connexion, tableau de bord, apparence, page personnalisable, flux et notifications.
8. **Itérations avec Erwan.** À chaque rendez-vous, l'équipe intègre ses suggestions.

Les dernières évolutions ajoutent une carte pour choisir sa radio à la première ouverture et des modules personnalisés pour les radios sans site.

## Conception : le comment

L'application Flutter combine quatre sources : l'API Radio Campus pour les contenus, PostgreSQL pour les radios et les gérants, Firebase pour les notifications et le cache local pour la radio par défaut.

*Schéma : architecture, 5 composants autour de l'application.*

L'application lit les contenus dans l'API Radio Campus avec une clé d'accès, stocke les radios et leurs gérants dans PostgreSQL, reçoit les notifications par Firebase et ouvre le site d'une radio quand le gérant l'a choisi.

### Choix techniques

| Composant | Technologie | Rôle |
| --- | --- | --- |
| Application | Flutter | Parcours auditeur et espace gérant dans une seule application |
| Contenus | API Radio Campus, accès par clé, endpoints décodés | Radios, émissions, podcasts, articles, thèmes, coordonnées, flux direct |
| Données radios et gérants | PostgreSQL | Informations de base des radios, comptes des gérants, relation entre une radio et son gérant. Remplace Supabase, difficile à héberger chez l'équipe |
| Notifications | Firebase Cloud Messaging | Envoi aux utilisateurs qui ont choisi la radio |
| Choix de l'auditeur | Cache local de l'application | Radio par défaut, sans compte utilisateur |

### Modèle de données

Le tableau suit les écrans de l'application. L'équipe doit le confronter au schéma réel de la base.

| Entité | Attributs | Stockage |
| --- | --- | --- |
| Radio | Nom, ville, slogan, texte « À propos », logo, couleur de page, coordonnées, flux du direct, mode d'affichage (appli ou site), adresse du site | API Radio Campus, réglages d'affichage du gérant |
| Gérant | Nom d'utilisateur, mot de passe | PostgreSQL |
| Relation radio et gérant | Rattache chaque gérant à sa radio | PostgreSQL |
| Module de page | Type, ordre, réglages (nombre d'éléments, thèmes, titre de section) | Réglages de la radio |
| Notification | Titre (100 caractères), message (500 caractères), radio émettrice | Envoi par FCM |
| Contenus | Émissions, podcasts, articles, thèmes | Lecture dans l'API |
| Choix de l'auditeur | Radio par défaut | Cache local de l'appareil |

*Schéma : modèle de données, 6 entités autour de la radio.*

Le gérant, les modules et les notifications se rattachent à une radio. Les contenus viennent de l'API et le choix de l'auditeur reste sur l'appareil.

### Flux de notification

1. Le gérant saisit un titre et un message dans l'onglet Notifs, puis appuie sur « Envoyer ».
2. L'envoi passe par Firebase Cloud Messaging.
3. Firebase distribue la notification aux appareils des utilisateurs qui ont choisi cette radio.
4. Le composant qui reçoit la demande du gérant et appelle Firebase reste à préciser.

*Schéma : flux de notification, 4 étapes.*

**Point à préciser.** Le composant qui relie l'application à PostgreSQL (serveur intermédiaire ou autre) n'est pas décrit ici.

## Interfaces

L'application compte deux parcours : celui de l'auditeur, qui mène de la carte à l'écoute, et celui du gérant, organisé en cinq onglets.

### Parcours de l'auditeur

1. **Première ouverture : la carte.** Les radios apparaissent en points sur une carte, avec une recherche par ville et un bouton « Utiliser ma position ». Des raccourcis couvrent l'outre-mer et l'étranger (Bruxelles, La Réunion, Sherbrooke). Un appui sur une ville met son point en évidence et ouvre une fiche, par exemple « Radio Campus Tours », avec deux boutons : « Juste écouter » et « Radio par défaut ».
2. **Explorer.** Cet onglet liste les 35 radios associatives et étudiantes du réseau. Chaque carte montre le logo, le nom, la ville et un bouton de lecture. La recherche porte sur le nom ou la ville. Un appui ouvre la même fenêtre de choix : radio par défaut ou écoute unique.
3. **Radio par défaut.** La radio choisie s'ouvre directement au lancement suivant. Le choix reste dans le cache local.
4. **Radio sans site.** La page affiche le logo, la ville, le nom, le slogan, le bouton « Écouter en direct », un texte « À propos » repliable, puis un bloc d'infos (ville, émissions, direct). Les modules choisis par le gérant suivent, avec la mention « Aucun contenu pour le moment » quand un module est vide, puis les actualités du réseau (date, titre, extrait, visuel). La couleur de la page vient du logo.
5. **Radio avec site.** Le site de la radio s'ouvre dans l'application. Un bandeau fixe reste au-dessus avec le nom de la radio, le bouton de lecture et le direct (titre et artiste en cours).

*Schéma : affichage d'une radio, 1 décision, 2 pages possibles.*

Le gérant choisit dans l'onglet Apparence entre la page de l'application et le site web de sa radio.

*Figure 1. Carte de première ouverture (à gauche) et fiche de Radio Campus Tours après un appui sur la ville (à droite).*

*Figure 2. Onglet Explorer avec les 35 radios (à gauche) et fenêtre de choix de la radio par défaut (à droite).*

*Figure 3. Page d'une radio sans site, Nebbia Campus Corte : présentation (à gauche), puis actualités du réseau (à droite).*

*Figure 4. Site de Radio Campus Orléans sous le bandeau du direct (à gauche) et écran de connexion du gérant (à droite).*

### Espace gérant

Le gérant se connecte avec un nom d'utilisateur et un mot de passe. Cinq onglets composent ensuite l'espace.

*Schéma : navigation du gérant, connexion et 5 onglets.*

| Onglet | Contenu |
| --- | --- |
| Accueil | Salutation et résumé de la radio : 15 podcasts publiés, 8 émissions, état du direct (actif), écoutes (affichage « Bientôt disponible »). Liste des 5 derniers podcasts. Aperçu de la page publique, avec la couleur extraite du logo et un bouton « Ouvrir ». |
| Apparence | Choix entre « Version appli » et « Mon site web », avec l'adresse du site (il s'ouvre sous un en-tête avec le direct). Logo en PNG ou JPG, 1 Mo maximum. Couleur de la page : choisie à la main ou extraite du logo. |
| Ma page | Liste des modules de la page, dans l'ordre d'affichage. Le gérant les réordonne par glisser-déposer, les supprime ou les règle en les touchant. |
| Flux | Adresse du flux direct, fournie par l'API, utilisée par le bouton « Écouter en direct » et le lecteur. Boutons « Tester l'écoute » et « Modifier ». |
| Notifs | Formulaire d'envoi : titre (100 caractères maximum), message (500 caractères maximum), bouton « Envoyer ». |

*Figure 5. Onglet Accueil du gérant : résumé de la radio et derniers podcasts (à gauche), aperçu de la page publique (à droite).*

*Figure 6. Onglet Apparence : version appli ou site web, logo, couleur (à gauche). Onglet Flux : adresse du direct et test d'écoute (à droite).*

*Figure 7. Onglet Notifs : formulaire d'envoi avec titre limité à 100 caractères et message limité à 500.*

### Modules de la page

Le bouton « Ajouter un module » propose ce catalogue. Les modules servent aux radios sans site, qui composent ainsi leur page.

| Module | Contenu |
| --- | --- |
| À la Une | Mise en avant d'un contenu |
| Actualités | Les derniers articles du réseau (5 dans l'exemple) |
| Derniers replays | Les derniers épisodes (10 dans l'exemple), de toutes les émissions |
| Articles par tags | Articles filtrés par thèmes du réseau, avec un titre de section facultatif |
| Émission à la une | Mise en avant d'une émission |
| Direct | Lecteur du flux en direct |

*Figure 8. Onglet Ma page de Nebbia Campus Corte avec ses deux modules (à gauche), puis le catalogue du bouton « Ajouter un module » (à droite).*

*Figure 9. Réglage du module « Articles par tags » : titre de section facultatif et liste des thèmes du réseau.*

### Version web

L'application tourne aussi dans un navigateur, en version web. La grille de l'onglet Explorer passe alors de 2 à 3 colonnes, et la page d'une radio avec site (Radio Campus Angers) affiche son site sous un bandeau avec le nom, le logo et le lecteur.

## Écarts avec le sujet et perspectives

L'application couvre l'essentiel du sujet. Deux points restent à confirmer : l'icône dynamique du lanceur et l'agenda.

| Exigence du sujet | État | Remarque |
| --- | --- | --- |
| Choix de la radio par l'utilisateur | Réalisé | Carte, liste Explorer, radio par défaut en cache local |
| Contenus de la radio issus des données du Desk | Partiel | Direct, replays, actualités, articles par tags, émission à la une. L'agenda n'apparaît pas dans le catalogue de modules visible |
| Site web de la radio affiché dans l'application | Réalisé | Site ouvert sous un bandeau avec le direct |
| Choix administrable par la radio | Réalisé | Bascule « Version appli » et « Mon site web » dans l'onglet Apparence |
| Notifications avec canaux séparés | Réalisé en partie | Envoi par le gérant via FCM aux utilisateurs qui ont choisi sa radio. Le cas de plusieurs radios favorites reste à confirmer |
| Icône du lanceur aux couleurs de la radio | À confirmer | Aucune capture ne le montre |
| Preuve de concept pour le conseil d'administration | En cours | Application fonctionnelle de bout en bout, des itérations continuent avec Erwan |

**Pistes d'évolution.** L'onglet Accueil du gérant prévoit déjà un compteur d'écoutes, affiché « Bientôt disponible ». Les modules de page forment un catalogue que de nouveaux types de contenu peuvent enrichir.

## Risques et points ouverts

Six points demandent une confirmation ou une décision avant la présentation au conseil d'administration.

| Point | Impact | Piste |
| --- | --- | --- |
| Icône du lanceur aux couleurs de la radio | Exigence du sujet non démontrée | Vérifier sur appareil. Les systèmes mobiles proposent des icônes alternatives embarquées dans l'application, à confirmer pour Android et iOS : prévoir d'embarquer les logos des radios |
| Agenda absent du catalogue de modules | Contenu du sujet couvert en partie | Ajouter un module Agenda si le Desk fournit les données |
| Plusieurs radios favorites | Canaux de notification par radio à confirmer | Vérifier qu'un utilisateur suit plusieurs radios et reçoit leurs notifications |
| Composant entre l'application et PostgreSQL | Architecture incomplète dans ce document | Décrire ce composant et la protection de ses accès |
| Dépendance à l'API et à sa clé d'accès | L'application s'arrête d'afficher du contenu si l'API tombe | Prévoir un message d'erreur clair quand l'API ne répond pas |
| Compteur d'écoutes « Bientôt disponible » | Indicateur du tableau de bord sans valeur | Choisir si le projet le livre ou le retire de la démonstration |

## Annexes

### Captures d'écran

| Figure | Contenu | Origine des captures |
| --- | --- | --- |
| 1 | Carte de première ouverture, fiche de Radio Campus Tours | Captures du 30 novembre 2026 |
| 2 | Explorer, fenêtre de choix de la radio par défaut | Fichier PDF, captures 1 et 2 |
| 3 | Radio sans site : présentation et actualités | Fichier PDF, captures 3 et 4 |
| 4 | Radio avec site, connexion gérant | Fichier PDF, captures 5 et 6 |
| 5 | Espace gérant : tableau de bord et aperçu | Fichier PDF, captures 7 et 8 |
| 6 | Espace gérant : apparence et flux audio | Fichier PDF, captures 9 et 10 |
| 7 | Espace gérant : notifications | Fichier PDF, capture 11 |
| 8 | Espace gérant : Ma page et catalogue de modules | Captures du 30 novembre 2026 |
| 9 | Module « Articles par tags » | Capture du 30 novembre 2026 |

## Glossaire

| Terme | Définition |
| --- | --- |
| Desk | Intranet de partage de programmes des radios de Radio Campus France |
| radiocampus.fr | Site public du réseau, alimenté par la base de données du Desk |
| Flux RSS | Fil qui publie les contenus d'une radio : émissions, articles |
| API | Interface qui donne accès aux données du réseau, avec une clé d'accès |
| Endpoint | Adresse de l'API qui renvoie un type de données |
| Flux direct | Adresse audio de l'antenne en continu |
| Gérant | Responsable de l'espace d'une radio dans l'application |
| Module | Bloc de contenu que le gérant place sur la page de sa radio |
| Cache local | Stockage sur l'appareil de l'utilisateur |
| FCM | Firebase Cloud Messaging, service de Google pour envoyer des notifications aux appareils |
| Flutter | Outil de Google pour créer une application native et web à partir d'un seul code |
| PostgreSQL | Système de gestion de base de données relationnelle |
| Supabase | Plateforme de base de données utilisée au début du projet, remplacée par PostgreSQL |
| Preuve de concept | Version de démonstration qui valide l'idée auprès du conseil d'administration |
