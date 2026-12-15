# Pêche & Aquarium (titre provisoire)

Jeu Roblox de pêche, de nuit au bord d'un lac : pêche des poissons de plus en plus rares, place-les dans ton aquarium
pour gagner des pièces chaque seconde (même hors ligne), puis achète de meilleures cannes.

Tout le jeu est en code (projet [Rojo](https://rojo.space)). Il n'y a aucun fichier `.rbxl` à maintenir.

## Lancer le jeu


1. Installer Rojo (par exemple `rokit add rojo-rbx/rojo`) et le plugin Rojo dans Roblox Studio.
2. Dans ce dossier : `rojo serve`
3. Dans Studio : ouvrir une place vide (Baseplate), puis **Rojo → Connect**.
4. Supprimer la Baseplate d'origine (le jeu crée son sol), puis **Play**.

Pour tester les sauvegardes dans Studio : *Game Settings → Security → Enable Studio Access to API Services*
(la place doit être publiée). Sans ça, le jeu marche mais ne sauvegarde pas.

Tester en Studio (ignoré en jeu publié) : `src/shared/Config/Dev.luau` → `FastBite` (touche en 1 s), `StartCoins`, `ForceRarity`.
En jeu, **Maj + 1 à 6** force la rareté du prochain poisson (1 = Commun … 6 = Mythique).
Dans la barre de commande : `workspace:SetAttribute("DevAutoFish", true)` ferre et tire tout seul.
Vérifier les effets de prise et de canne, rareté par rareté : `docs/TEST-EFFETS.md`.

ignoré en jeu publié). Remettre `1` avant de publier.

## Mise à jour automatique de la place

Chaque push sur `main` ou sur une branche `claude/…` reconstruit le jeu et le **publie directement** sur ta place Roblox
(`.github/workflows/publish.yml`). Dans Studio, il suffit de rouvrir la place pour avoir la dernière version.

Réglage, une seule fois :

1. Dans Studio, ouvrir `GrowAnAquarium.rbxlx` (ou une Baseplate) puis *Fichier → Publier sur Roblox* → **nouvelle expérience**.
2. [create.roblox.com/credentials](https://create.roblox.com/credentials) → **Create API Key** (ou modifier la clé de Car Wash) :
   API System **universe-places** → cette expérience → **Write**. Accepted IP : `0.0.0.0/0`. Copier la clé.
3. Sur GitHub, dans ce dépôt : *Settings → Secrets and variables → Actions* :
   - onglet **Secrets** : `ROBLOX_API_KEY` = la clé ;
   - onglet **Variables** : `UNIVERSE_ID` et `PLACE_ID` (sur create.roblox.com, menu « ⋯ » de l'expérience
     → *Copy Universe ID*, et de la place → *Copy Place ID*).
4. Onglet **Actions** → *Publier sur Roblox* → **Run workflow** pour tester.

Si la publication échoue avec *409 Server is busy* : fermer la place dans Studio, puis relancer le workflow.

Attention : la publication **remplace** la place. Tout ce qui est ajouté à la main dans Studio est écrasé.
## Organisation du code

| Dossier | Contenu |
|---|---|
| `src/shared/GameConfig.luau` | **Tout l'équilibrage** : raretés, poissons, cannes, mini-jeu, aquarium, économie, carte, effets par rareté, textures |
| `src/shared` | `Odds` (tirages, cotes « 1 sur X », valeur et revenu), `RodModel` et `FishModel` (modèles 3D en code), `Creatures` (8 espèces en maillage animé, chargées par `AquariumService`), `FishSpacing` (les poissons d'un bassin se contournent, et contournent le décor), `Layout`, `Net`, `Weighted`, `Format`, `Util`, `Config/Net` (anti-spam par remote), `Config/Audio`, `Config/Dev` |
| `src/server/Services` | `DataService` (ProfileStore), `MapService` (lac, ponton, boutique, nuit), `AquariumService` (8 parcelles), `IncomeService` (revenu et hors ligne), `FishingService` (tirage au lancer, validation du mini-jeu), `InventoryService` (vente), `RodService` (achat, canne en main) |
| `src/server` | `init.server` (arrivée des joueurs, téléportation), `SelfCheck` (vérifications et 100 000 lancers par canne en Studio), `Map/Props`, `Packages/ProfileStore` |
| `src/client/Controllers` | `Tween`, `UIKit` (panneaux, boutons, fenêtres, notifications), `VFX` (effets monde, caméra, écran), `Hud`, `Inventory`, `Shop`, `RodShowcase` (socles et présentation d'achat), `RodFx` (signature de chaque canne : impact du flotteur, socles), `Fishing` (lancer, mini-jeu), `RarityReveal` (prise en plans de cinéma selon la rareté), `Fish` (poissons qui nagent), `Ambience`, `Preview`, `State` |
| `src/replicatedfirst` | Écran de chargement |
| `assets/vfx` | `make_vfx.js` : textures d'effets et icônes en PNG |
| `docs` | `ECONOMIE.md` (cotes, prix, progression), `LANCEMENT.md` (textures à importer, réglages) |
