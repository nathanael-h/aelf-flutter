import 'package:aelf_flutter/models/changelog_entry.dart';

/// Newest first: the about screen shows the first entry as « Nouvelle
/// version » and the rest under « Historique des changements ».
final List<ChangelogEntry> changelogEntries = [
  ChangelogEntry(
      version: "2.1.2", date: "14/12/2026", description: """Nouveautés :
- Propre du diocèse de Mende.
- Les heures auxquelles l’application passe d’un office à l’autre sont réglables dans les paramètres (« Heures des offices »).
- L’application revient à l’office en cours après une heure d’absence, au lieu de deux.
- Une barre de défilement, que l’on peut faire glisser, dans les offices et dans la Bible.
- Deux boutons permettent d’ajuster finement la taille du texte.
- Quand les versets imprécatoires sont masqués, leurs numéros sont indiqués, par exemple [6–9].
- En mode « Avancé », les fêtes changeantes se règlent dans un écran à part.

Corrections :
- Laudes, Lectures, Vêpres : des conclusions erronées de plusieurs oraisons sont supprimées.
- Rang de certaines mémoires dans les calendriers diocésains.
- Annonces des lectures de la messe conformes au lectionnaire.
- Majuscules aux noms des diocèses et des lieux.
- Diverses corrections de textes."""),
  ChangelogEntry(
      version: "2.1.1", date: "11/12/2026", description: """Nouveautés :
- Propres des diocèses d’Auch et d’Amiens.
- Saint Charles de Foucauld et saint Daniel Brottier : leurs textes sont disponibles dans tous les diocèses français qui les célèbrent.
- Tierce, Sexte, None et Complies du temps pascal : quand une seule antienne vaut pour toute la psalmodie, elle n’est dite qu’au début et à la fin.

Corrections :
- Le psaume invitatoire proposé n’est plus l’un des psaumes de l’office des lectures du jour.
- Antiennes invitatoires de l’Avent.
- Magnificat : les versets 46 et 47 sont distingués.
- Cantiques latins : les demi-versets sont rétablis.
- Diverses corrections de textes."""),
  ChangelogEntry(
      version: "2.0.2", date: "07/12/2026", description: """Nouveautés :
- Les offices peuvent être exportés en PDF, avec le bouton « Partager ».
- Propres des diocèses de Vannes et de Toulouse.
- Hors temps ordinaire, l’hymne proposée change d’un jour à l’autre aux Lectures, à Laudes et aux Vêpres.
- En mode « Simple », on peut choisir entre les différentes messes d’une même fête (Noël, messes de la veille…).

Corrections :
- La messe du jour s’affiche en premier, et non plus la messe de la veille.
- Chaque samedi soir, les Complies sont celles de la veille du dimanche.
- Le retour au mode « Simple » rétablit tous les textes en français.
- Le menu latéral ne répète plus la célébration déjà mise en titre.
- Marie, Mère de l’Église : les hymnes françaises sont proposées en premier.
- Diverses corrections de textes."""),
  ChangelogEntry(
      version: "2.0.1", date: "01/12/2026", description: """Nouveauté :
- Le Magnificat suit désormais la traduction liturgique révisée de la Bible.

Corrections :
- Aux premières Vêpres et aux Complies de veille (samedi soir, veille de solennité), le menu latéral et l’en-tête de l’office indiquent désormais la semaine et l’année liturgique du lendemain, par exemple la veille du 1er dimanche de l’Avent.
- Le dimanche, l’année liturgique A, B ou C est indiquée ; en semaine, l’année paire ou impaire. La lettre du dimanche ne s’affiche plus les autres jours.
- Les fêtes du jour ne sont plus listées quand l’office affiché est déjà celui du lendemain (premières Vêpres, Complies de veille).
- La liste des fêtes du jour s’affiche aussi en mode « Avancé ».
- Psaume 144 : correction du texte proposé certains jours de semaine et pour le Christ Roi.
- Corrections de plusieurs partitions de tons de psaumes.
- Diocèse de Grenoble-Vienne : mise à jour et corrections des textes propres.
- Meilleure mise en page des textes grecs, et diverses corrections de textes."""),
  ChangelogEntry(
      version: "2.0.0",
      date: "28/11/2026",
      description:
          """Bienvenue dans cette nouvelle version de l’application AELF !

Beaucoup de nouvelles fonctionnalités sont à découvrir, pour vous aider à être au plus proche de ce que propose la richesse de la liturgie de l’Église.

L’application démarre en mode « Simple », mais vous pouvez la passer dans les paramètres en mode « Avancé » pour accéder aux nouvelles fonctionnalités :

- Intégration de l’office pour la Dédicace de votre église et de l’office des défunts
- Intégration des propres de quelques diocèses, plus sont à venir
- Accès à toute la palette de mémoires obligatoires et facultatives, et choix du commun
- Possibilité de passer une fête en solennité locale, pour la fête patronale de l’église paroissiale ou autre
- Affichage d’un calendrier liturgique
- Les Cantiques Évangéliques peuvent être affichés en langues anciennes (latin et grec)
- Les Psaumes et Cantiques peuvent être affichés en hébreu ou grec
- Géolocalisation possible pour avoir les spécificités des diocèses et pays francophones
- Interface retravaillée avec une police avec empattements. Il est possible de repasser à une police plus moderne
- Des partitions de tons de psaumes
- Office des lectures : lectures bibliques sur deux ans
- Un nouvel affichage vertical, en plus de l’affichage horizontal habituel (par onglets)
- La possibilité d’afficher ou de masquer les versets imprécatoires (entre crochets)
- Le bouton « référence biblique », présent dans la liturgie et qui ouvre le même texte dans la Bible, est désormais plus visible et plus joli
- Les informations sont désormais visibles dans le menu latéral gauche
"""),
  ChangelogEntry(
      version: "1.14.0",
      date: "08/04/2026",
      description:
          """Dans la Bible, nous sauvegardons le dernier livre et chapitre (ou psaume) lu. Nous pouvons y retourner après coup, un bouton se trouve en haut de la liste des livres de l’Ancien Testament. Cela devrait nous aider à lire la Bible plus facilement. \n \nAux nouveaux venus de la paroisse de Romans-sur-Isère, et d’ailleurs !"""),
  ChangelogEntry(
      version: "1.13.0",
      date: "13/12/2025",
      description:
          """Corrections. Office des lectures: correction d’un bug empêchant l’affichage."""),
  ChangelogEntry(
      version: "1.12.0",
      date: "01/12/2025",
      description: """Bible: correction d’un bug sur l’ordre des versets."""),
  ChangelogEntry(
      version: "1.11.0",
      date: "27/10/2025",
      description:
          """Bible: mise à jour des textes, cela apporte les corrections disponibles sur aelf.org/bible.
Lectures : l’auteur des lectures patristiques est de nouveau indiqué.
Date : correction de la date affichée dans deux cas: 
- si l’application reste ouverte après minuit, ce sera bien affiché "Hier" ; 
- le 8ème jour précédent ou suivant était présenté comme le "dernier" ou "prochain" par erreur."""),
  ChangelogEntry(
      version: "1.10.0",
      date: "08/10/2025",
      description:
          """Dans l’office des lectures, ajout du verset manquant après les psaumes.
Dans le menu de gauche, correction de la couleur active en mode nuit.
Correction d'un bug empêchant le téléchargement des messes en avance : désormais les lectures de la messe sont aussi disponibles sans accès à internet.
Maintenance générale."""),
  ChangelogEntry(
      version: "1.9.0",
      date: "15/08/2025",
      description:
          "Alignement des numéros de verset et sous-titres, améliorations de l’interface."),
  ChangelogEntry(
    version: "1.8.0",
    date: "06/07/2025",
    description: "Correction des titres de la Bible.",
  ),
  ChangelogEntry(
    version: "1.7.0",
    date: "14/03/2025",
    description:
        "Ajout du calendrier liturgique de Monaco. Pour le sélectionner, il faut ouvrir les paramètres de l’application.",
  ),
  ChangelogEntry(
    version: "1.6.0",
    date: "05/01/2025",
    description:
        "L’onglet informations a été retravaillé pour afficher plusieurs fêtes lorsque cela est nécessaire.",
  ),
  ChangelogEntry(
    version: "1.5.0",
    date: "11/07/2024",
    description:
        "L’affichage est plus agréable sur les grands écrans et tablettes.\nDans la liturgie, certaines références bibliques n’étaient pas reconnues, le titre ne correspondait pas à l’office affiché. Ces bugs sont corrigés.",
  ),
  ChangelogEntry(
    version: "1.4.0",
    date: "26/03/2024",
    description:
        "Dans la messe et les offices, la plupart des références sont cliquables et ouvriront la lecture dans la Bible.\nL’application s’ouvrira sur le bon office selon le jour et l’heure.\nCorrection d’un oubli, les épîtres sont désormais affichées.",
  ),
  ChangelogEntry(
    version: "1.3.0",
    date: "31/10/2023",
    description:
        "Dans la Bible, les versets sont alignés, ce qui rend la présentation plus élégante et la lecture plus agréable.",
  ),
  ChangelogEntry(
    version: "1.2.0",
    date: "23/10/2023",
    description:
        "Dans la Bible, si vous effectuez une recherche, lorsque vous toucherez un des versets trouvés, les versets figurant dans les résultats seront mis en valeur dans le chapitre. Correction d'un bug d'affichage sur les appareils ayant une encoche, en mode paysage. Correction de l'affichage des résultats de la recherche avec le mode nuit.",
  ),
  ChangelogEntry(
    version: "1.1.0",
    date: "28/09/2023",
    description:
        "Dans la Bible, correction d’un bug : seul le 1er psaume s’ouvrait, dans la recherche on tombait uniquement sur le 1er chapitre. Dans la messe, les références du texte sont mieux présentées, ce qui facilite la compréhension.",
  ),
  ChangelogEntry(
    version: "1.0.0",
    date: "23/07/2023",
    description:
        "Nouveautés : On peut copier le texte de la Bible et de la liturgie pour le partager ailleurs. J’ai aussi fait une grosse maintenance générale sur le code et des corrections de bugs : poignées de sélection de la même couleur que le fond si le thème sombre est activé, la région n’était pas sauvegardée après un redémarrage de l’application, le zoom appliqué depuis les réglages du téléphone ne vient plus en doublon du zoom défini dans l’application, la liturgie ne devrait plus revenir sur la première page aléatoirement. Je cherche plus de personnes pour tester les mises à jour avant une diffusion générale, veuillez cliquer sur le lien indiqué plus haut.",
  ),
  ChangelogEntry(
    version: "0.0.10",
    date: "22/05/2023",
    description:
        "Nouveautés : Zoom à 2 doigts (partout), corrections de bugs (lectures brèves, et autres).",
  ),
  ChangelogEntry(
    version: "0.0.9",
    date: "12/11/2022",
    description:
        "La taille du texte est réglable dans les paramètres. Désormais, quand l'app est ouverte, la mise en veille de l’écran est désactivée. Les titres de livre s’affichent sur deux lignes dans les résultats de la recherche si nécessaire. Maintenance générale de l’application.",
  ),
  ChangelogEntry(
    version: "0.0.8",
    date: "14/04/2022",
    description:
        "Ajout d’une fonctionnalité majeure : la recherche dans le texte intégral de la Bible.",
  ),
  ChangelogEntry(
    version: "0.0.7",
    date: "14/12/2021",
    description:
        "Correction : ajout de l’hymne mariale après la bénédiction pour les complies, résolution d’un bug empêchant l’accès hors ligne à la liturgie, et d’un autre bloquant le chargement de certains offices.",
  ),
  ChangelogEntry(
    version: "0.0.6",
    date: "24/02/2021",
    description:
        "Vous pouvez basculer entre les thèmes clair et sombre depuis le bouton situé dans le coin supérieur droit.",
  ),
  ChangelogEntry(
    version: "0.0.5",
    date: "30/01/2021",
    description:
        "Adaptez la liturgie au calendrier liturgique de votre diocèse ! Le choix est accessible dans le nouveau menu paramètres.",
  ),
  ChangelogEntry(
    version: "0.0.4",
    date: "22/09/2020",
    description:
        "Dans la Bible, il est désormais possible de sélectionner et copier le texte pour le partager, ou le garder dans ses notes.",
  ),
  ChangelogEntry(
    version: "0.0.3",
    date: "26/06/2020",
    description:
        "Correction d'une erreur : si le psaume de la messe est un cantique, il n'était pas affiché dans les versions précédentes.",
  ),
  ChangelogEntry(
    version: "0.0.2",
    date: "01/06/2020",
    description:
        "Correction d'un bug où le sélecteur de date ne s'affichait pas.",
  ),
  ChangelogEntry(
    version: "0.0.1",
    date: "18/05/2020",
    description: "Première version publiée",
  ),
];
