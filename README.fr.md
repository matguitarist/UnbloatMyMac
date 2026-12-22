<img src="docs/screenshots/icon.webp" width="420" alt="Icône UnbloatMyMac en versions par défaut, sombre, teintée et translucide">

# UnbloatMyMac

> [English version](README.md)

Une app Mac native qui désactive ce que vous n’utilisez pas : Apple Intelligence, télémétrie, animations lentes, fenêtres intrusives et agents de mise à jour en arrière-plan. Elle peut aussi rapprocher le comportement du Mac de celui d’un PC Windows.

Chaque réglage est facultatif, présenté avant d’être appliqué et entièrement réversible.

![Vue d’ensemble d’UnbloatMyMac](docs/screenshots/overview.webp)

## Ce qu’il peut modifier

| Catégorie | Exemples |
| --- | --- |
| **Apple Intelligence** | Outils d’écriture, Genmoji, Image Playground, Baguette graphique, ChatGPT, résumés Mail/Notes/Safari, prédictions en ligne, Siri et services de modèles en arrière-plan |
| **Confidentialité** | Analyse du Mac, partage Siri et dictée, publicités personnalisées, suggestions web Spotlight et Rechercher, Game Center, Temps d’écran, Handoff, télémétrie Chrome/Edge/Firefox |
| **Sécurité** | Coupe-feu, mode furtif, Session à distance, Événements Apple distants, AirDrop limité aux contacts, utilisateur invité, réveil réseau ; contrôle d’état pour FileVault, Gatekeeper, SIP, réponses de sécurité et ouverture de session automatique |
| **Performances** | Animations de fenêtres, Coup d’œil et Finder, apparition instantanée du Dock, Mission Control plus rapide, analyse photo, App Nap, Power Nap, indexation Spotlight |
| **Agacements** | Clic sur le fond d’écran, widgets du bureau, alertes de plantage, demande Time Machine, ouverture de Photos pour l’iPhone, ombres et miniature des captures |
| **Finder** | Extensions de fichiers, fichiers cachés, barres de chemin et d’état, dossiers en premier, recherche dans le dossier courant, pas de `.DS_Store` sur réseau/USB, dossier Bibliothèque |
| **Dock et fenêtres** | Apps récentes, icônes rebondissantes, apps ouvertes seulement, effet d’échelle, ordre des Spaces, mosaïque sans marge |
| **Saisie** | Correction automatique, majuscules automatiques, guillemets et tirets intelligents, menu d’accents, répétition rapide des touches |
| **Mode Windows** | Sens de défilement Windows, touches F standard, touches Début et Fin, double-clic pour agrandir, ancrage aux bords, barres de défilement toujours visibles, Dock en barre des tâches, disques sur le bureau |

- **Apps recommandées :** suggère des logiciels gratuits et outils en ligne de commande installés en un clic via [Homebrew](https://brew.sh) (macCurrent, Mole, Vorssaint, AltTab, Rectangle, Maccy, Oh My Posh, outils d’IA locale, LuLu…). Rien ne s’installe sans votre clic.
- **Éléments en arrière-plan et Stockage :** désactive les agents tiers, nettoie caches, données Xcode/Simulateur, anciens installeurs, instantanés locaux Time Machine, résidus d’apps supprimées et dossiers de compilation (`node_modules`, `target`, `.build`), sans jamais toucher au Trousseau, à iCloud Drive, Mail, Messages ou Photos.
- **Configurer pour moi et préréglages :** assistant en 6 questions, plus les préréglages **Recommandé**, **Confidentialité maximale**, **Performances** et **Mode Windows**.
- **Ligne de commande (`unbloatmymac`)**, recherche (`⌥⌘F`), export/import de réglages, **Historique** avec **Tout annuler**, **Journal d’activité** et interface en français et en anglais (`Réglages › Général`).

<p>
  <img src="docs/screenshots/intelligence.webp" width="49%" alt="Page Apple Intelligence">
  <img src="docs/screenshots/review.webp" width="49%" alt="Feuille de vérification des changements">
</p>

## Fonctionnement

- **Vérification d’abord :** les interrupteurs ne font que préparer les changements ; **Vérifier les changements** montre tout avant d’appliquer.
- **Annulation exacte :** l’ancienne valeur de chaque réglage est enregistrée dans `~/Library/Application Support/UnbloatMyMac/journal.json`.
- **Profils et services :** les restrictions Apple Intelligence passent par un profil de configuration réversible dans Réglages Système › Général › Gestion de l’appareil ; SIP reste toujours actif.

## Prérequis et installation

macOS 26 ou plus récent. Téléchargez la dernière version depuis [Releases](../../releases) et glissez **UnbloatMyMac** dans Applications.

## Compiler depuis les sources

```bash
git clone https://github.com/matguitarist/UnbloatMyMac.git
cd UnbloatMyMac
./build.sh --open        # compile, signe, installe dans ~/Applications et lance
swift test --scratch-path ~/Library/Developer/UnbloatMyMac/test-build
tools/selftest.sh
```

## Licence

MIT. Voir [LICENSE](LICENSE). Utilisez à vos propres risques : l’app modifie des réglages système.
