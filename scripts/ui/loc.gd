extends Node
## Texts (French / English here, Tunisian in loc_tn.gd)
## and the small set of saved preferences.

signal changed

const FILE := "user://settings.cfg"
var lang := "fr"
var player_name := ""
var music := true
var sound := true
var online := true                # last choice between an online and a local table

const TXT := {
	"subtitle": ["Le rami du café, comme à la maison", "The café card game, just like home"],
	"solo": ["Jouer contre l'ordinateur", "Play against the computer"], "host": ["Créer une table", "Host a table"],
	"join": ["Rejoindre une table", "Join a table"], "rules": ["Règles du jeu", "How to play"], "quit": ["Quitter", "Quit"],
	"name": ["Votre nom", "Your name"], "players": ["Joueurs", "Players"], "opening": ["Ouverture (hbout)", "Opening (hbout)"],
	"rising": ["Ouverture croissante", "Rising opening"], "freich": ["Freich", "Freich"], "zal3a": ["Zal3a (+50)", "Zal3a (+50)"],
	"tafdhil": ["Tafdhil (+100)", "Tafdhil (+100)"], "rami_sec": ["Rami sec (points doublés)", "Rami sec (double points)"],
	"target": ["Élimination à", "Out at"], "start": ["Commencer", "Start"], "back": ["Retour", "Back"], "leave": ["Quitter la table", "Leave table"],
	"table_options": ["Règles de la table", "Table rules"], "address": ["Adresse de l'hôte", "Host address"], "connect": ["Rejoindre", "Join"],
	"lan": ["Tables trouvées sur ce réseau", "Tables found on this network"], "lan_none": ["Recherche en cours…", "Searching…"],
	"lobby": ["Salle d'attente", "Waiting room"], "bot_seat": ["Ordinateur", "Computer"], "wait_host": ["En attente de l'hôte…", "Waiting for the host…"],
	"share": ["Vos amis peuvent rejoindre avec :", "Friends can join with:"], "upnp": ["Ouvrir à Internet (UPnP)", "Open to the Internet (UPnP)"],
	"upnp_wait": ["Ouverture du port sur la box…", "Opening the port on your router…"], "upnp_ok": ["Internet : %s", "Internet: %s"],
	"upnp_fail": ["La box n'a pas ouvert le port. Voir le README pour jouer à distance.", "The router did not open the port. See the README for remote play."],
	"connecting": ["Connexion…", "Connecting…"], "net_fail": ["Connexion impossible.", "Could not connect."], "net_lost": ["Connexion à l'hôte perdue.", "Lost the connection to the host."],
	"net_full": ["La table est complète.", "The table is full."], "net_version": ["Version du jeu différente de celle de l'hôte.", "Your game version differs from the host's."],
	"net_port": ["Impossible d'ouvrir le port %d.", "Could not open port %d."],
	"your_turn_draw": ["À vous : piochez, ou prenez la défausse", "Your turn: draw, or take the discard"], "your_turn_play": ["Posez vos combinaisons, puis jetez une carte", "Lay your melds, then throw a card"],
	"turn_of": ["Au tour de %s", "%s's turn"], "stage": ["Poser la sélection", "Lay selection"], "open": ["Ouvrir", "Open"], "need": ["%d / %d", "%d / %d"],
	"unstage": ["Reprendre", "Take back"], "throw": ["Jeter", "Throw"], "return": ["Rendre la carte et piocher", "Return card and draw"],
	"sort_combo": ["Combinaisons", "Melds"], "sort_suit": ["Couleurs", "Suits"], "sort_rank": ["Valeurs", "Ranks"], "sort": ["Trier :", "Sort:"],
	"freich_call": ["Demander freich", "Call freich"], "freich_ask": ["%s demande freich : redistribuer ?", "%s calls freich: deal again?"], "freich_yes": ["Freich !", "Freich!"], "freich_no": ["Kamel", "Kamel"],
	"refused": ["non freich", "hold open"],
	"freich_risk": ["Si vous refusez et n'ouvrez pas de la manche : +50", "If you refuse and never open this round: +50"],
	"note_refused": ["%s a refusé le freich et n'a pas ouvert (+50)", "%s refused freich and never opened (+50)"], "sc_refused": ["freich refusé +50", "freich refused +50"],
	"freich_wait": ["Vote du freich…", "Freich vote…"],
	"gift_ask": ["Tafdhil : à qui donnez-vous ce joker (+100) ?", "Tafdhil: who gets this joker (+100)?"], "gift_wait": ["%s distribue ses jokers…", "%s is giving jokers away…"],
	"need_pure": ["il manque une tierce sans joker", "needs a joker-free run"], "threshold": ["Ouverture : %d", "Opening: %d"],
	"wait": ["2 tours sans ouvrir", "No opening for 2 turns"], "wait_n": ["Ouverture dans %d tours", "Opening in %d turns"], "wait_1": ["Ouverture au prochain tour", "Opening next turn"],
	"your_turn_draw_only": ["À vous : piochez", "Your turn: draw"], "your_turn_wait": ["Jetez une carte, vous ne pouvez pas encore ouvrir", "Throw a card, you cannot open yet"],
	"err_wait": ["Pas d'ouverture pendant les deux premiers tours", "No opening during the first two turns"], "err_wait_take": ["Pendant les deux premiers tours, piochez dans le talon", "During the first two turns, draw from the stock"],
	"pts_n": ["%d pts", "%d pts"], "sc_hand": ["main %d", "hand %d"], "sc_closed": ["pas ouvert %d", "not opened %d"], "sc_sec": ["doublé", "doubled"], "sc_joker": ["joker +%d", "joker +%d"], "sc_zal3a": ["zal3a +50", "zal3a +50"],
	"stock_n": ["%d cartes", "%d cards"], "opened": ["Ouvert", "Open"], "dealer": ["Jaray", "Jaray"], "out": ["Éliminé", "Out"], "me": ["Vous", "You"],
	"round": ["Manche %d", "Round %d"], "round_won": ["%s ferme la manche !", "%s closes the round!"], "round_drawn": ["Manche nulle : plus de cartes", "Drawn round: no cards left"],
	"match_won": ["%s gagne la partie !", "%s wins the match!"], "next": ["Manche suivante", "Next round"], "menu": ["Menu principal", "Main menu"], "points": ["Points", "Points"], "total": ["Total", "Total"], "left_cards": ["Cartes restantes", "Cards left"],
	"note_zal3a": ["Zal3a : %s a donné la carte de fermeture (+50)", "Zal3a: %s fed the closing card (+50)"], "note_tafdhil": ["Tafdhil : %s reçoit un joker (+100)", "Tafdhil: %s gets a joker (+100)"], "note_sec": ["Rami sec de %s : points doublés", "Rami sec by %s: double points"],
	"ev_open": ["%s ouvre avec %d", "%s opens with %d"], "ev_rebuild": ["La défausse est remélangée", "The discard pile is reshuffled"], "ev_swap": ["%s récupère un joker", "%s takes a joker back"], "ev_yes": ["%s : freich !", "%s: freich!"], "ev_no": ["%s : kamel", "%s: kamel"], "ev_left": ["%s est parti, l'ordinateur joue à sa place", "%s left, the computer takes over"], "ev_joined": ["%s est revenu", "%s is back"],
	"chat": ["Discussion", "Chat"], "chat_hint": ["Écrire un message…", "Write a message…"],
	"mode_local": ["Local", "Local"], "mode_online": ["En ligne", "Online"],
	"local_note": ["Même Wi-Fi, sans Internet. Application Android et Windows.", "Same Wi-Fi, no Internet needed. Android and Windows apps."],
	"online_note": ["Par Internet, avec un code : téléphone, PC, navigateur.", "Over the Internet, with a code: phone, PC, browser."],
	"online_none": ["Le mode en ligne n'est pas disponible sur cet appareil. Utilisez la version navigateur.", "Online mode is not available on this device. Use the browser version."],
	"room_app": ["Gardez le jeu ouvert à l'écran : c'est lui qui distribue les cartes.", "Keep the game open on screen: it deals the cards."],
	"code_bad": ["Le code du salon a 6 caractères.", "A room code has 6 characters."], "room_hint": ["Code ou lien", "Code or link"],
	"room": ["Code à donner à vos amis :", "Code to give your friends:"], "room_wait": ["Création du salon…", "Creating the room…"], "room_copy": ["Copier le lien d'invitation", "Copy the invitation link"], "room_copied": ["Lien copié", "Link copied"],
	"room_tab": ["Gardez cet onglet visible : c'est lui qui distribue les cartes.", "Keep this tab visible: it deals the cards."], "room_code": ["Code du salon", "Room code"], "room_go": ["Rejoindre le salon %s", "Join room %s"], "room_none": ["Ce salon n'existe pas ou a été fermé.", "That room does not exist or was closed."],
	 "music": ["Musique", "Music"], "sound": ["Sons", "Sounds"], "fullscreen": ["Plein écran", "Full screen"],
	"err_turn": ["Ce n'est pas votre tour", "It is not your turn"], "err_draw_first": ["Piochez d'abord", "Draw first"], "err_already_drawn": ["Vous avez déjà pioché", "You have already drawn"],
	"err_first_discard": ["La première carte jetée ne se prend pas", "The first discard cannot be taken"], "err_empty": ["La défausse est vide", "The discard pile is empty"],
	"err_meld": ["Ce n'est pas une combinaison valable", "That is not a valid meld"], "err_pure": ["Il faut une tierce sans joker pour ouvrir", "You need a joker-free run to open"], "err_points": ["Pas assez de points pour ouvrir", "Not enough points to open"],
	"err_use_taken": ["La carte prise doit servir ce tour, ou être rendue", "Use the card you took this turn, or return it"], "err_keep_one": ["Gardez une carte à jeter", "Keep one card to throw"], "err_open_first": ["Ouvrez d'abord votre jeu", "Open first"],
	"err_no_fit": ["Cette carte ne va pas ici", "That card does not fit there"], "err_joker_discard": ["On ne jette pas un joker", "You cannot throw a joker"], "err_select": ["Choisissez au moins 3 cartes", "Select at least 3 cards"], "err_one": ["Choisissez une seule carte", "Select a single card"], "err_freich": ["Trop tard pour freich", "Too late for freich"],
}

const RULES_FR := """[b]But du jeu[/b]
Se débarrasser de ses 14 cartes en formant des combinaisons. Deux jeux de 52 cartes et 4 jokers. Chacun pour soi.

[b]Combinaisons[/b]
• [b]Tierce[/b] : au moins 3 cartes qui se suivent dans la même couleur. L'as va avant le 2 ou après le roi, jamais entre les deux.
• [b]Brelan / carré[/b] : 3 ou 4 cartes de même valeur, toutes de couleurs différentes.
• Un joker par brelan ; plusieurs dans une tierce s'ils ne se touchent pas.

[b]Un tour[/b]
1. Piochez, ou prenez la dernière carte jetée. Avant d'avoir ouvert, cette carte doit servir à votre ouverture ; sinon rendez-la et piochez.
2. Posez vos combinaisons si vous le pouvez.
3. Jetez une carte.
Le jaray (donneur) reçoit 15 cartes et commence en jetant. Personne ne peut prendre cette première carte.

[b]Hbout (ouverture)[/b]
La première pose doit valoir au moins 71 points et contenir une tierce sans joker. Chaque ouverture suivante doit dépasser la précédente. Figures, 10 et as : 10 points ; as devant un 2 : 1 point ; le joker vaut la carte qu'il remplace.
Pendant les deux premiers tours de chaque manche, personne ne peut ouvrir ni prendre la carte jetée (option de la table).

[b]Après l'ouverture[/b]
Complétez toutes les combinaisons de la table, et reprenez un joker en posant la vraie carte. Dans un brelan, le joker se libère quand les quatre couleurs sont là.

[b]Fermer[/b]
Posez tout sauf une carte, puis jetez-la.
• [b]Tafdhil[/b] : les jokers restés en main du gagnant sont offerts, +100 chacun.
• [b]Zal3a[/b] : si le gagnant ferme avec la carte que vous venez de jeter, vous prenez +50.

[b]Points[/b]
Le gagnant marque 0. Celui qui n'a pas ouvert prend 100. Les autres comptent leur main (figures et as 10, joker 50) à sa valeur exacte : un 2 compte 2. À 401 on est éliminé ; le plus petit total gagne.

[b]Freich[/b]
En début de manche, tant que personne n'a posé et avant la quatrième pioche, un joueur peut demander une nouvelle donne. Il faut l'accord de tous ; un seul « kamel » et on continue. Celui qui refuse doit ouvrir avant la fin de la manche, sinon il prend 50 points de plus.

[b]Commandes[/b]
Cliquez pour sélectionner, glissez pour ranger la main, poser, compléter ou jeter."""

const RULES_EN := """[b]Goal[/b]
Get rid of your 14 cards by laying melds. Two 52-card decks and 4 jokers. Everyone plays for themselves.

[b]Melds[/b]
• [b]Run (tierce)[/b]: 3 or more cards in sequence in one suit. The ace goes below the 2 or above the king, never both.
• [b]Set[/b]: 3 or 4 cards of the same rank, all in different suits.
• One joker per set; several in a run as long as they do not touch.

[b]A turn[/b]
1. Draw, or take the last discard. Before you have opened, that card must be part of your opening; otherwise return it and draw.
2. Lay melds if you can.
3. Throw one card.
The jaray (dealer) gets 15 cards and starts by throwing one. Nobody may take that first card.

[b]Hbout (opening)[/b]
Your first lay-down must be worth at least 71 points and include a joker-free run. Each later opening must beat the previous one. Faces, tens and aces are worth 10; an ace below a 2 is worth 1; a joker is worth the card it stands for.
During the first two turns of each round, nobody may open or take the discard (a table option).

[b]After opening[/b]
Extend any meld on the table, and take a joker back by laying the real card. In a set, the joker is released once all four suits are there.

[b]Closing[/b]
Lay everything but one card, then throw it.
• [b]Tafdhil[/b]: jokers left in the winner's hand are given away, +100 each.
• [b]Zal3a[/b]: if the winner closes with the card you just threw, you get +50.

[b]Points[/b]
The winner scores 0. Anyone who has not opened takes 100. The others count their hand (faces and aces 10, joker 50) at its exact value: a 2 counts 2. At 401 you are out; the lowest total wins.

[b]Freich[/b]
At the start of a round, before any lay-down and before the fourth draw, a player may ask for a new deal. Everyone must agree; a single "kamel" and play goes on. Whoever refuses must open before the round ends, or takes 50 extra points.

[b]Controls[/b]
Click to select; drag to arrange your hand, lay, extend or throw."""

func _ready() -> void:
	var c := ConfigFile.new()
	lang = {"fr": "fr", "ar": "tn"}.get(OS.get_locale_language(), "en")
	if c.load(FILE) == OK:
		var saved := str(c.get_value("ui", "lang", lang))
		lang = saved if saved in ["fr", "en", "tn"] else "fr"
		player_name = str(c.get_value("ui", "name", ""))
		music = bool(c.get_value("ui", "music", true))
		sound = bool(c.get_value("ui", "sound", true))
		online = bool(c.get_value("ui", "online", true))

func save() -> void:
	var c := ConfigFile.new()
	c.set_value("ui", "lang", lang)
	c.set_value("ui", "name", player_name)
	c.set_value("ui", "music", music)
	c.set_value("ui", "sound", sound)
	c.set_value("ui", "online", online)
	c.save(FILE)
	changed.emit()

func t(key: String) -> String:
	if lang == "tn" and LocTn.TXT.has(key):
		return "\u200f" + LocTn.TXT[key]      # right to left even when a Latin name comes first
	return TXT[key][1 if lang == "en" else 0] if TXT.has(key) else key

func rules_text() -> String:
	return LocTn.RULES if lang == "tn" else RULES_EN if lang == "en" else RULES_FR
