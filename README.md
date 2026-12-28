# Rami Tounsi

Tunisian Rami in 3D, made with Godot 4.8. Play alone against the computer, or with 2 to 4 friends on the same network or over the Internet. In French and English.

![The table](docs/table.jpg)

## Play in the browser

**https://amenksouri.github.io/Rami_tounsi/**

Works on a computer, and on a phone held sideways. To play together, one player chooses **Host a table** and sends the six-letter code or the invitation link; the others open the link. The host's browser deals the cards, so it must stay open.

Players on the downloaded version can join the same tables in **Online** mode.

## Play the downloaded version

Download the zip for your system from the **Releases** page, extract it and start `RamiTounsi` (keep the `libwebrtc_native...` file next to it). Nothing to install. Windows may warn that the publisher is unknown, because the program is not signed.

| Action | How |
| --- | --- |
| Draw / take the discard | Click the pile |
| Select cards | Click them (right-click clears) |
| Lay a meld | Select it, then **Lay selection**, or drag it onto the table |
| Open | Lay your melds, then **Open** once the total is reached |
| Extend a meld or take a joker back | Drag the card onto the meld |
| Throw | Drag the card to the discard |
| Arrange your hand | Drag cards, or use the sort buttons |
| Chat | **Chat** button or Enter; Escape closes it |
| Full screen | F11 |

When a joker fits several places, the order of the cards in your hand decides.

### Android

Copy `RamiTounsi.apk` to the phone, open it, and allow installation from this source when Android asks. Android 7 or later. Online mode is not available on 32-bit phones; use the browser version there.

## Play with friends (downloaded version)

One player chooses **Host a table**, the others **Join a table**. Empty seats are played by the computer. If someone drops out, the computer takes over until they rejoin with the same name.

**Host a table** and **Join a table** offer two modes:

| Mode | Who can share the table | How to join |
| --- | --- | --- |
| **Local** | Windows, Linux and Android on the same Wi-Fi, no Internet needed | The table appears by itself, or type the host's address |
| **Online** | Windows, Linux, Android and browser, over the Internet | Type the six-letter code or paste the invitation link |

The host must keep the game open on screen. More about **Local** mode:

- **Same Wi-Fi or network:** the table appears by itself in the list. Allow the game through the firewall when Windows asks.
- **Over the Internet without a code:** the host presses **Open to the Internet (UPnP)** and sends the address shown. If the router refuses, forward **UDP port 47777** to the host's computer.
- **If neither works** (many mobile and shared connections block incoming traffic): install the same virtual network such as Tailscale or Radmin VPN on each computer, and join with the host's address on it.

The host's computer deals and checks every move, and each player only receives their own cards. Only the host could cheat, by modifying the game.

## How online rooms work

GitHub Pages only serves files, so there is no game server. Players are linked directly with WebRTC. Two public MQTT brokers (EMQX and HiveMQ) introduce them, with messages encrypted using the room code, and public STUN servers (Google and Cloudflare) help find a route. Players in the same room can learn each other's IP address, as in any direct connection. Some company or mobile networks block direct links; try another network if joining fails.

## Rules used

Rules differ from one café to the next, so most can be changed when creating a table.

- Two decks and 4 jokers, 14 cards each. The *jaray* gets 15 and throws first; nobody may take that card.
- **Hbout:** the first lay-down needs 71 points (or 51) and a run without a joker. Each later opening must beat the last one.
- Before opening, a card taken from the discard must be used in the opening.
- Sets hold one joker; runs can hold several that do not touch. The ace is low or high, never in the middle.
- After opening you can extend every meld and swap a joker for the real card.
- **Closing** always ends with a discard. **Zal3a:** +50 for whoever threw the closing card. **Tafdhil:** jokers left to the winner are given away, +100 each.
- Nobody may open, or take the discard, during their first two turns of a round (can be switched off).
- Not opened: 100 points. Otherwise the exact value of the hand: faces and aces 10, jokers 50, a 2 counts 2.
- Out at 401. With four players the match ends when two are out; the lowest total wins.
- **Freich:** a new deal at the start of a round, if everyone agrees. Whoever refuses must open before the round ends, or takes 50 extra points.

## Develop

Open the folder in Godot 4.8 (standard build).

```
godot --headless --path . -s tests/run_tests.gd        # rules and full bot matches
godot --path . -- solo click                           # drives the real interface with mouse events
godot --headless --path . --export-release Windows build/windows/RamiTounsi.exe
```

### Publish the browser version

```
godot --headless --path . --export-release Web build/web/index.html
```

Push the content of `build/web` to the `gh-pages` branch. In the repository, **Settings > Pages** must use **Deploy from a branch**, `gh-pages`, `/ (root)`.

| Folder | Content |
| --- | --- |
| `scripts/core` | Rules, match state, computer player (no display code) |
| `scripts/net` | Hosting, joining, discovery, browser rooms, chat |
| `scripts/table`, `scripts/ui` | 3D table, menus, texts |
| `tools` | Python scripts that generate the cards, sounds and textures |

The Arabic letters use the [Vazirmatn](https://github.com/rastikerdar/vazirmatn) font (SIL Open Font License, in `assets/fonts`). All cards, sounds and music are original and generated by the scripts in `tools`. Online mode in the downloaded version uses [webrtc-native](https://github.com/godotengine/webrtc-native) 1.2.2, included in `addons/webrtc_native` with its licences.
