# sado_Conso

Addon **WoW Forever** pour les consommables : un panneau à l'hôtel des ventes qui dit s'il vaut mieux acheter ou crafter chaque conso, et une barre de conso cliquable avec la durée des buffs.

*English version below.*

## Installation

1. Télécharge `sado_Conso-<version>.zip` dans [Releases](../../releases) et décompresse-le dans `World of Warcraft/_forever_/Interface/AddOns/`, pour obtenir `AddOns/sado_Conso/sado_Conso.toc`.
2. Ou : **Code → Download ZIP**, décompresse dans `AddOns/` et renomme le dossier `sado_Conso-main` en `sado_Conso` (le dossier `tools` dedans ne sert pas en jeu).
3. Conseillé : [Auctionator](https://www.curseforge.com/wow/addons/auctionator). Les recherches et les prix passent par lui.

L'addon s'affiche dans la langue de ton client (français ou anglais).

## Comment ça marche

### Premier lancement

Au premier chargement de chaque perso, un petit assistant demande :
- la **spé** de tes talents principaux et, si tu as une double spé, celle de tes talents secondaires (la liste suit tes talents actifs) ;
- si tu **speedrun** : les objets de vitesse (Nifty Stopwatch, Rocket Boots, Skull of Impending Doom, Swiftness Potion) vont dans la barre ;
- si tu es **ingénieur** (détecté avec tes métiers) : Goblin Sapper Charge, Dense Dynamite, Thorium Grenade. Sinon, les versions utilisables par tous : EZ-Thro Dark Bomb, SAF-T Clever Dynamite, EZ-Thro Thorium Grenade ;
- avec plusieurs spés, la **barre** : spé actuelle seulement, une barre fusionnée, ou une barre par spé.

Un petit tour en 5 étapes suit. `/sconso setup` relance l'assistant.

### Une liste par spé, prête à l'emploi et entièrement modifiable

À la première connexion, l'addon crée une **liste par défaut** pour ta classe et ta spé (conso de raid et de donjon qui existent sur Forever). Elle suit ta spé active toute seule (par exemple Prot / Fury).

Cette liste n'est qu'un point de départ. Tape `/sconso` pour ouvrir l'éditeur :

- ajouter un conso : Maj-clic dessus, glisser-déposer dans la fenêtre, son ID ou son nom, ou le **catalogue** ;
- le retirer, changer l'ordre par glisser-déposer (aperçu en direct) ;
- régler la quantité voulue (par défaut la pile max), s'il va dans la barre, et son seuil d'alerte ;
- créer, copier, renommer ou supprimer des listes, revenir à la liste par défaut, utiliser une liste pour ta spé ;
- **exporter / importer** une liste sous forme de texte (des ID d'objets, donc valable dans toutes les langues).

Le catalogue est rangé **par slot de cumul** : les objets d'un même slot ne se cumulent pas (un flacon, un élixir de Force, une nourriture Bien nourri...). Un **!** orange dans ta liste signale un conso qui ne se cumule pas avec un autre de la liste.

![L'éditeur /sconso et le catalogue](screenshots/editor.png)

### À l'hôtel des ventes

À l'ouverture de l'HV, un panneau s'affiche à droite (déplaçable ; il revient à sa place à la prochaine ouverture). Chaque ligne donne le prix du conso fini, le coût des composants et l'écart : **vert = crafter coûte moins cher**, **rouge = acheter coûte moins cher**.

- **Clic** sur une ligne : Auctionator cherche l'objet et tous ses composants, avec les quantités pour en crafter un. Cliquer un résultat ouvre la fenêtre d'achat déjà réglée sur cette quantité.
- **Maj-clic** : l'objet seul. **Clic droit** : l'éditeur.
- La fenêtre **Cheapest way** à côté montre la façon la moins chère de l'obtenir : quoi acheter, où (HV ou marchand), quoi crafter. La quantité se change dedans.
- Les composants craftés (par exemple Stonescale Oil pour le Flask of the Titans) sont achetés, sauf si les crafter fait gagner au moins 5 % du coût total (réglable).
- Les buffs des Blasted Lands (R.O.I.D.S., Ground Scorpok Assay, Cerebral Cortex Compound, Lung Juice Cocktail, Gizzard Gum) sont dans le panneau : un clic cherche les objets à rapporter pour la quête (Snickerfang Jowl, Scorpok Pincer...), avec les quantités, et Cheapest way donne le coût de la quête.
- Ce que tu as déjà est déduit : les composants dans tes sacs, ta banque et ton courrier (gardés en mémoire depuis ta dernière visite à la banque et à la boîte aux lettres, plus ce que tu viens d'acheter à l'HV et qui t'y attend) ne sont plus à acheter. Cheapest way les liste sous « Déjà possédé », et la recherche ne demande que le reste.
- Le catalogue contient aussi les versions moins chères (Iron Grenade, élixirs mineurs, potions inférieures, pierres, huiles et nourritures de bas niveau), pour les persos en montée de niveau ou les petits budgets.
- Les objets qui ne s'achètent pas à l'HV (bijoux liés quand ramassés, récompenses de quête...) restent dans la barre mais pas dans le panneau HV (colonne « HV » de l'éditeur).

![Panneau HV, recherche Auctionator et Cheapest way](screenshots/ah.png)

### La barre de conso

- Un bouton par conso coché « Barre ». Clic = utiliser l'objet.
- Sur l'icône : durée restante du buff, nombre en sacs (rouge à 0), recharge, et **bordure rouge** : en raid si le buff manque ou finit bientôt (5 min par défaut, réglable par conso), en zone de repos si la pile est vide (pour penser à racheter).
- Pierres, huiles et poisons : un clic affiche tes armes **MH / OH**, clique celle à enchanter.
- Les gadgets (Nifty Stopwatch, Rocket Boots, Dragonling...) vont sur une deuxième ligne, bordure verte si équipés.
- Affichée toujours, seulement en instance, hors combat, ou jamais. Verrouillage depuis `/sconso`.
- **Transparence** (bouton dans `/sconso`) : opacité des icônes tant que la souris n'est pas sur la barre, avec une valeur différente possible dans le monde, en zone de repos, en donjon et en raid.
- Sur Forever, la durée des buffs n'est pas lisible en combat : la barre continue le décompte depuis la dernière lecture hors combat.

![La barre de conso](screenshots/bar.png)

### Commandes

`/sconso` éditeur · `/sconso setup` assistant · `/sconso bar` afficher/cacher la barre · `/sconso lock` / `unlock` · `/sconso ah` panneau HV · `/sconso reset` replacer la barre · `/sconso stock <objet>` d'où vient ton compte (sacs, banque, courrier)

## Il manque un objet ?

Le catalogue vient des données du client Forever et des guides actuels. **S'il manque un conso, ou si une liste par défaut ne colle pas à ta spé, dis-le moi** (issue GitHub ou Discord) avec le nom ou l'ID de l'objet.

---

# sado_Conso (English)

**WoW Forever** addon for consumables: a panel at the auction house that tells you whether to buy or craft each consumable, and a clickable consumable bar with buff timers.


## Install

1. Download `sado_Conso-<version>.zip` from the [Releases](../../releases) page and unzip it into `World of Warcraft/_forever_/Interface/AddOns/`, so that you get `AddOns/sado_Conso/sado_Conso.toc`.
2. Or: **Code → Download ZIP**, unzip it into `AddOns/` and rename the folder `sado_Conso-main` to `sado_Conso` (the `tools` folder inside is not needed in game).
3. Optional but recommended: [Auctionator](https://www.curseforge.com/wow/addons/auctionator). Searches and prices go through it.

## How it works

### First launch

On each character's first load, a short wizard asks:
- the **spec** of your primary talents and, with dual spec, of your secondary talents (the list follows your active talents);
- whether you **speedrun**: run-speed items (Nifty Stopwatch, Rocket Boots, Skull of Impending Doom, Swiftness Potion) go on the bar;
- whether you are an **engineer** (detected from your professions): Goblin Sapper Charge, Dense Dynamite, Thorium Grenade. Otherwise, the versions anyone can use: EZ-Thro Dark Bomb, SAF-T Clever Dynamite, EZ-Thro Thorium Grenade;
- with several specs, the **bar**: current spec only, one merged bar, or one bar per spec.

A 5-step quick tour follows. `/sconso setup` runs the wizard again.

### A list per spec, ready to use and fully customizable

The first time you log in, the addon builds a **default list** for your class and spec (raid and dungeon consumables that exist on Forever). It follows your active spec on its own (for example Prot / Fury).

That list is only a starting point. Type `/sconso` to open the editor:

- add a consumable: shift-click it, drag it into the window, type its ID or name, or pick it from the **catalog**;
- remove it, reorder by drag and drop (live preview);
- set the wanted quantity (by default the max stack), choose whether it goes on the bar, and set its warning threshold;
- create, copy, rename or delete lists, go back to the default list, and use a list for your current spec;
- **export / import** a list as a text string (item IDs, so it works in every client language).

The catalog is sorted **by stacking slot**: items in the same slot do not stack (one flask, one Strength elixir, one Well Fed food...). An orange **!** in your list marks a consumable that does not stack with another one in the list.

![The /sconso editor and the catalog](screenshots/editor.png)

### At the auction house

When the AH opens, a panel appears on its right (you can drag it; it comes back docked next time). One row per consumable shows the finished price, the cost of the reagents, and the difference: **green = crafting is cheaper**, **red = buying is cheaper**.

- **Click** a row: Auctionator searches the item and all its reagents, with the quantities needed to craft one. Clicking a result opens the buy window already set to that quantity.
- **Shift-click**: the item only. **Right-click**: open the editor.
- The **Cheapest way** window next to it shows the cheapest way to get the item: what to buy, where (AH or vendor), and what to craft. Change the quantity there.
- Crafted reagents (for example Stonescale Oil for Flask of the Titans) are bought, unless crafting them saves at least 5% of the total cost (setting).
- Blasted Lands buffs (R.O.I.D.S., Ground Scorpok Assay, Cerebral Cortex Compound, Lung Juice Cocktail, Gizzard Gum) are in the panel: a click searches the items the quest asks for (Snickerfang Jowl, Scorpok Pincer...), with the quantities, and Cheapest way gives the cost of the quest.
- What you already own is deducted: reagents in your bags, bank and mailbox (remembered from your last visit to the bank and the mailbox, plus what you just bought at the AH and is waiting there) are no longer to buy. Cheapest way lists them under "Already owned", and the search only asks for the rest.
- The catalog also has the cheaper versions (Iron Grenade, minor elixirs, lesser potions, stones, oils and low-level food), for leveling characters or small budgets.
- Items you cannot buy at the AH (bind-on-pickup trinkets, quest rewards...) stay on the bar but not in the AH panel ("AH" column in the editor).

![AH panel, Auctionator search and Cheapest way](screenshots/ah.png)

### The consumable bar

- One button per consumable ticked "Bar". Click it to use the item.
- On the icon: remaining buff time, count in bags (red at 0), cooldown, and a **red border**: in raids when the buff is missing or ends soon (5 min by default, per consumable), in rested areas when the stack is empty (a reminder to restock).
- Stones, oils and poisons: a click shows your **MH / OH** weapons, then click the one to enchant.
- Gadgets (Nifty Stopwatch, Rocket Boots, Dragonling...) go on a second row, with a green border when equipped.
- Shown always, in instances only, out of combat, or never. Lock / unlock it from `/sconso`.
- **Transparency** (button in `/sconso`): icon opacity while the mouse is not over the bar, with an optional different value in the world, in rested areas, in dungeons and in raids.
- Buff times cannot be read in combat on Forever: the bar keeps counting down from the last reading taken out of combat.

![The consumable bar](screenshots/bar.png)

### Commands

`/sconso` editor · `/sconso setup` wizard · `/sconso bar` show/hide the bar · `/sconso lock` / `unlock` · `/sconso ah` AH panel · `/sconso reset` reset the bar position · `/sconso stock <item>` where your count comes from (bags, bank, mail)

## Missing an item?

The catalog was built from the Forever client data and current guides. **If a consumable is missing, or a default list looks wrong for your spec, tell me** (GitHub issue or Discord) with the item name or ID.
