# Grow an Aquarium (titre provisoire)

Jeu Roblox cozy : élève des poissons qui grandissent en temps réel, même hors ligne, revends-les, achète de nouveaux œufs.

Tout le jeu est en code (projet [Rojo](https://rojo.space)). Il n'y a aucun fichier `.rbxl` à maintenir.

## Lancer le jeu

1. Installer Rojo (par exemple `rokit add rojo-rbx/rojo`) et le plugin Rojo dans Roblox Studio.
2. Dans ce dossier : `rojo serve`
3. Dans Studio : ouvrir une place vide (Baseplate), puis **Rojo → Connect**.
4. Supprimer la Baseplate d'origine (le jeu crée son sol), puis **Play**.

Pour tester les sauvegardes dans Studio : *Game Settings → Security → Enable Studio Access to API Services*
(la place doit être publiée). Sans ça, le jeu marche mais ne sauvegarde pas.

Réglage obligatoire dans *Game Settings* : **8 joueurs maximum** par serveur (8 parcelles).

Tester plus vite en Studio : `src/shared/Config/Dev.luau` → `TimeScale = 10` (croissance et éclosions ×10,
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
| `src/shared/Config` | **Tout l'équilibrage** : `Fish` (espèces, stades), `Eggs` (prix, durées, tables de tirage), `Rarities`, `Economy`, `Aquarium`, `Map`, `Net` (anti-spam par remote), `Data` (sauvegarde), `Dev` |
| `src/shared` | `Growth` (croissance et revenu calculés depuis des horodatages), `Layout` (positions sur l'île), `Net` (remotes centralisés), `Weighted` (tirages pondérés), `Format`, `Util` |
| `src/server/Services` | `DataService` (ProfileStore, migrations), `MapService` (île), `AquariumService` (parcelles), `ShopService` (achat d'œufs), `EggService` (incubateurs, éclosion), `FishService` (vente, rangement, verrou), `IncomeService` (coffre, hors ligne), `ClockService` (boucle 1 s) |
| `src/server` | `init.server` (arrivée des joueurs), `SelfCheck` (vérifications en Studio), `Packages/ProfileStore` |
| `src/client/Controllers` | `State`, `UI`, `Hud`, `Home`, `Shop`, `Incubators`, `Fish` (poissons animés côté client), `Chest`, `Welcome`, `Inventory` |
