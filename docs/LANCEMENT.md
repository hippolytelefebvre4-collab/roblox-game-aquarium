# Lancement : ce qu'il reste à faire à la main

## 1. Game Settings (Studio)
- **Joueurs max : 8** (une parcelle par joueur).
- Security : *Enable Studio Access to API Services* (sauvegardes en test), *Allow HTTP Requests* inutile.
- Monetization : activer les produits ; Communication : activer les **Experience Notifications**.

## 2. Ids Robux à remplir (`src/shared/Config/Monetization.luau`)
Créer chaque **Pass** et **Developer Product** dans le Creator Hub (Monetization), puis copier l'id dans `passId` / `productId`.
Tant qu'un id vaut `0`, le bouton affiche « Bientôt » et rien n'est vendable. Les prix (Robux) de la config sont indicatifs :
le vrai prix est celui saisi sur le Creator Hub.

Test sans Robux : `Config/Dev.luau` → `ReceiptTest = true`, Play en Studio : la sortie doit afficher
`[Robux] Test des reçus : OK (+100 perles une seule fois)`. Remettre `false` ensuite.

## 3. Musiques (`src/shared/Config/Audio.luau`)
Mettre des ids d'assets audio (Creator Store, libres d'usage) par zone. `0` = silence.

## 4. Notifications d'expérience
Le jeu propose au joueur de les activer (bouton 🔔 dans l'encart de gauche, jamais imposé).
L'**envoi** se fait depuis l'extérieur du jeu par l'API Open Cloud *User Notifications*
(un message par modèle créé dans le Creator Hub : « Ton Poisson Légendaire est adulte ! », « Ta récompense du jour t'attend »).
Il faut un petit serveur ou une tâche planifiée qui appelle cette API avec une clé `user-notification:write` :
pas inclus ici, à faire plus tard si les notifications sont activées.

## 5. Images (à faire toi-même)
| Image | Format |
|---|---|
| Icône du jeu | 512 × 512 PNG/JPG (affichée en carré arrondi), pas de texte trop petit |
| Miniatures | 1920 × 1080 (16:9), jusqu'à 10 images ; vidéo possible (30 s max) |
| Icônes de game pass | 512 × 512 (affichées en cercle : garder le sujet au centre) |
| Icônes de produits | 512 × 512 |
| Badges (plus tard) | 512 × 512 (affichés en cercle) |

**Icônes de l'interface** (déjà dessinées) : `assets/ui/icons/*.png` (256 × 256).
1. Studio → *Asset Manager* → *Bulk Import* → choisir les 13 PNG.
2. Clic droit sur chaque image → *Copy Asset ID*.
3. Coller dans `UI.Icons` (`src/client/Controllers/UI.luau`) : `home = "rbxassetid://123…"`.
Tant qu'un id est vide, l'emoji est affiché à la place. Maquettes : fichier Figma « Port Corail — UI ».
Pour changer une icône : modifier `assets/ui/make_icons.py`, puis `python3 make_icons.py` et `node render_icons.js`.

## 6. Avant d'ouvrir au public
- `Config/Dev.luau` : `TimeScale = 1`, `SpamTest = false`, `ReceiptTest = false`.
- `Config/Codes.luau` : vérifier les codes et leurs dates d'expiration.
- Jouer 30 min sur mobile (Studio → *Device Emulator*, puis un vrai téléphone).
