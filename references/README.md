# Images de référence (refonte pêche / aquarium)

Images extraites des 3 vidéos de référence, à 1 image par seconde (`sNN.jpg` = seconde NN − 1).
Elles servent uniquement de référence de style : ne copier aucun logo, texte ni personnage.
Ce dossier n'est pas dans `src/` : Rojo ne l'envoie pas dans le jeu.

| Dossier | Vidéo | Images clés |
|---|---|---|
| `ref1-interface/` | Interface « Simulator » (personnage jaune) | `s02` HUD du bas + colonne de tuiles · `s06`-`s07` Boutique (onglets à droite, cartes, prix verts) · `s09` fenêtre AVANT > APRÈS · `s11`-`s12` autres fenêtres |
| `ref2-cannes/` | Cannes à pêche, lac de nuit | `s01`-`s02` socle Bambou · `s03`-`s06` armé, lancer, flotteur, ondes · `s08` socle Océan · `s12` prise Océan · `s14`-`s15` socle Néon · `s18` prise Néon · `s21` socle Lave · `s25` prise Lave · `s27`-`s28` socle Céleste · `s31`-`s33` prise Céleste (eau étoilée) |
| `ref3-rarete/` | Compteur « 1 sur X » | `s01` HUD et bouton d'action · `s03`-`s08` compteur qui défile, rayons, glitch, flashs · `s13`-`s20` cinématique (gros plan, aura, fond étoilé) · `s26`-`s27` titre d'impact · `s37` texte d'impact final |
| `planches/` | Les 3 | Planches de 12 images par vidéo (horodatées) et agrandissements de l'interface et du compteur |

## Maquettes Figma (`figma/`)

Fichier Figma : https://www.figma.com/design/cdzZ4EsebYpJNGwfIdCGli
C'est la source à suivre pour toute l'interface 2D (couleurs, polices, tailles, coins arrondis, contours).

| Fichier | Contenu |
|---|---|
| `figma/00-ressources.png` | Planche des ressources : icônes (boutique, inventaire, aquarium, canne, pièce, poisson) et fonds |
| `figma/01-systeme-composants.png` | Système et composants : boutons (7 couleurs), bouton Fermer, pastille d'alerte, tuile de menu, barre du HUD, onglets de fenêtre, étiquettes de rareté, carte poisson, socles des 7 cannes |
| `figma/ecran-1-jeu-lac.png` | Écran 1 : le jeu au lac (HUD, tuiles, bouton d'action) |
| `figma/ecran-2-mini-jeu.png` | Écran 2 : mini-jeu de pêche (jauge CHARGE / MAX, bouton TIRER) |

Écrans pas encore faits dans Figma : Boutique, Achat de canne, Aquarium AVANT > APRÈS, Inventaire, Révélations Légendaire / Mythique. Les construire avec les mêmes composants.

## Images prêtes pour le jeu (`assets/ui/`)

- `assets/ui/icons-figma/` : les 6 icônes de la planche Ressources, détourées (fond transparent), 256 × 256 px : `boutique`, `inventaire`, `aquarium`, `canne`, `piece`, `poisson`.
- `assets/ui/bg-lac-nuit.png` et `assets/ui/bg-aquarium-nuit.png` : fonds 1536 × 864 (écrans de chargement, fonds de fenêtres).

À téléverser sur Roblox (outil `tools/upload_assets`) puis à référencer par leur identifiant d'asset.
