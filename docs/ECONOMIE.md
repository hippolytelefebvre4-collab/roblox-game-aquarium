# Économie : progression attendue

Simulation (60 parties, script maison) avec les valeurs actuelles de `src/shared/Config` :
joueur **en ligne en continu**, 3 couveuses, 10 places, il achète l'œuf le plus cher qu'il peut payer **et qui est en stock**
(réassort toutes les 5 min, stock limité par joueur), vend son poisson le moins rentable quand l'aquarium est plein.
**Sans** améliorations, pêche, bassins, épave, roue, quêtes, calendrier ni hors ligne : c'est donc un **plafond pessimiste**.

| Rareté | Premier poisson (médiane) | Source principale |
|---|---|---|
| Commun | tout de suite (œuf de bienvenue, 10 s) | Œuf de Lagon (50 🪙) |
| Peu commun | ~2 min | Œuf de Lagon (15 %) puis Récif |
| Rare | ~18 min | Œuf de Récif (10 %), Œuf du Large (37 %) |
| Épique | ~2 h 20 | Œuf du Large (3 %), Œuf Abyssal (40 %, niveau 10) |
| Légendaire | ~9 h | Œuf Abyssal (9,5 %), Œuf Doré (28 %, niveau 20) — **et le jour 7 du calendrier en garantit un** |
| Mythique | ~20 h (seulement 23 % des parties en 60 h) | Œuf Abyssal (0,5 %), Œuf Doré (2 %), série de 60 jours |
| Secret | événements uniquement (0,1 % de l'Œuf d'Événement) | Œuf d'Événement, croisement secret |

Le goulot n'est pas l'argent mais le **stock** : l'Œuf Abyssal n'est en stock qu'à 5 % des réassorts (≈ 1 fois par 100 min)
et l'Œuf Doré à 1 % (≈ 1 fois par 8 h).

## Ce que les autres sources changent

- **Calendrier** : Légendaire garanti au jour 7, Abyssal au jour 14, Doré au jour 30, Mythique au jour 60.
- **Pêche / bassins / épave** : Œufs Nocturnes et de l'Épave (Rares/Épiques) sans dépendre du stock.
- **Améliorations** (Filtre, Chauffage) : croissance et incubation jusqu'à ~×2 → les temps ci-dessus baissent d'environ 30-40 %.
- **Quêtes** : Œuf Abyssal à l'étape 20 de l'histoire (≈ 1re heure) → premier Épique souvent avant 1 h.

## Réglages proposés si les tests montrent un rythme trop lent

1. `Eggs.AbyssEgg.stock.chance` 0,05 → 0,08 (premier Épique ~1 h 30, Légendaire ~6 h).
2. `Eggs.GoldenEgg.stock.chance` 0,01 → 0,02.
3. Ne pas toucher aux Mythiques : ils doivent rester un objectif de plusieurs jours.

Relancer la simulation après un changement : demander à Claude « relance la simulation économique ».
