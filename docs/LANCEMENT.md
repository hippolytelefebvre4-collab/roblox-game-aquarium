# Lancement : ce qu'il reste à faire à la main

## 1. Game Settings (Studio)
- **Joueurs max : 8** (une parcelle d'aquarium par joueur).
- Security : *Enable Studio Access to API Services* (sauvegardes en test). *Allow HTTP Requests* inutile.

## 2. Textures et icônes (`assets/vfx`)
Générées par `node assets/vfx/make_vfx.js` (Node seul, aucune dépendance). Tant qu'un id est vide, le jeu utilise une texture
Roblox intégrée ou un dessin de secours : tout marche sans import, mais c'est moins joli.

1. Studio → *Asset Manager* → *Bulk Import* → choisir les PNG ci-dessous.
2. Clic droit sur chaque image → *Copy Asset ID*.
3. Coller dans `GameConfig.Textures` (`src/shared/GameConfig.luau`), champ `id` de la ligne dont le `file` correspond :
   `SunRays = { file = "assets/vfx/sun_rays.png", id = "rbxassetid://123…", … }`.

| Fichier | Nom dans `GameConfig.Textures` | Usage |
|---|---|---|
| `assets/vfx/sun_rays.png` | `SunRays` | rayons tournants des révélations (Épique et plus) |
| `assets/vfx/ring.png` | `Ring` | anneaux d'onde de choc |
| `assets/vfx/glow.png` | `Glow` | halos, lucioles |
| `assets/vfx/sparkle.png` | `Sparkle` | étincelles en croix, poussières |
| `assets/vfx/star.png` | `Star` | étoiles (cinématique Mythique, Canne Céleste) |
| `assets/vfx/starfield.png` | `Starfield` | ciel étoilé de la cinématique |
| `assets/vfx/nebula.png` | `Nebula` | nébuleuse de la cinématique |
| `assets/vfx/lava_cracks.png` | `LavaCracks` | Canne de Lave |
| `assets/vfx/beam_gradient.png` | `BeamGradient` | cônes de lumière des socles |
| `assets/vfx/splash.png` | `Splash` | éclaboussures |
| `assets/vfx/ripple.png` | `Ripple` | ronds dans l'eau |
| `assets/vfx/bubble.png` | `Bubble` | bulles |
| `assets/vfx/shine.png` | `Shine` | reflet qui balaie les boutons |
| `assets/vfx/stripes.png` | `Stripes` | rayures des barres de progression |
| `assets/vfx/icons/shop.png` | `IconShop` | tuile Boutique |
| `assets/vfx/icons/bag.png` | `IconBag` | tuile Inventaire |
| `assets/vfx/icons/aquarium.png` | `IconAquarium` | tuile Aquarium |
| `assets/vfx/icons/rod.png` | `IconRod` | tuile Cannes |
| `assets/vfx/icons/coin.png` | `IconCoin` | pièce |

## 3. Musique (`src/shared/Config/Audio.luau`)
`Music` = id d'un asset audio libre d'usage (Creator Store), `0` = silence.

## 4. Images de la page du jeu (à faire toi-même)
| Image | Format |
|---|---|
| Icône du jeu | 512 × 512 PNG/JPG (affichée en carré arrondi) |
| Miniatures | 1920 × 1080 (16:9), jusqu'à 10 images ; vidéo possible (30 s max) |

## 5. Avant d'ouvrir au public
- `Config/Dev.luau` : `ForceRarity = nil`, `FastBite = false`, `StartCoins = 0` (ignorés hors Studio de toute façon).
- Jouer 30 min sur mobile (Studio → *Device Emulator*, puis un vrai téléphone).
