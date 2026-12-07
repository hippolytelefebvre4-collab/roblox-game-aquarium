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
| `src/shared/Config` | **Tout l'équilibrage** : `Fish`, `Eggs`, `Rarities`, `Mutations`, `Economy`, `Aquarium`, `Upgrades`, `Decorations`, `Levels`, `Breeding`, `Quests`, `Index`, `Fishing`, `TidePools`, `Wreck`, `Wheel`, `Daily`, `Codes`, `World`, `Social`, `Events` (événements, week-ends, saisons), `Monetization` (ids Robux), `Audio`, `Map`, `Net` (anti-spam par remote), `Data`, `Dev` |
| `src/shared` | `Growth` (croissance et revenu depuis des horodatages), `Bonuses` (améliorations, beauté, passes), `EventClock`, `World` (jour/nuit, météo), `Rewards`, `IndexProgress`, `Layout`, `Net`, `Weighted`, `Format`, `Util` |
| `src/server/Map` | `Props` : décor réutilisable (palmiers, lampadaires, étals, barrières, PNJ, panneaux de lieu) utilisé par `MapService` et les parcelles |
| `src/server/Services` | Données : `DataService` (ProfileStore, migrations) · Monde : `MapService`, `WorldService`, `ClockService` · Aquarium : `AquariumService`, `EggService`, `FishService`, `IncomeService`, `UpgradeService`, `DecorationService`, `BreedingService`, `RebirthService` · Sources d'œufs : `ShopService`, `FishingService`, `TidePoolService`, `WreckService`, `WheelService`, `DailyService`, `CodesService` · Progression : `ProgressService` (relais), `LevelService`, `QuestService`, `IndexService`, `RewardService` · Social : `SocialService`, `TradeService`, `AnnounceService`, `LeaderboardService` · `EventService`, `MonetizationService`, `AnalyticsService` |
| `src/server` | `init.server` (arrivée des joueurs), `SelfCheck` (vérifications en Studio), `Packages/ProfileStore` |
| `src/client/Controllers` | Un contrôleur par écran : `Hud`, `UI`, `State`, `Shop`, `Incubators`, `Fish`, `Inventory`, `Fishing`, `Tides`, `Wheel`, `Daily`, `Codes`, `World`, `Index`, `Dive`, `Upgrades`, `Decorations`, `Breeding`, `Rebirth`, `Quests` (tutoriel), `Social`, `Trade`, `Store`, `Events`, `Settings` (musique), `FX` |
| `src/replicatedfirst` | Écran de chargement |
| `docs` | `ECONOMIE.md` (progression attendue), `LANCEMENT.md` (ids à remplir, formats d'images, notifications) |
