# Sang for Omarchy

Run [Sang](https://github.com/hardik88t/sang), the watch party, from the [Omarchy](https://omarchy.org) bar.

<img src="docs/card.png" alt="The Sang card: server, tailnet and internet switches, the password, rooms with who's in them and a Kick button, and the switches every room follows" width="420">

The icon is Sang's mark. It lights up while Sang runs, shows how many people are in, and gets a globe when Sang is on the internet. Click it for the card:

- **Server, Tailnet, Internet.** Three switches, each on top of the one before. *Tailnet* gives Sang an https address on your Tailscale network. *Internet* opens that address to everyone through Tailscale Funnel, after a warning, and only once Sang has a password.
- **One password** over everything but this PC: every room, the library and the rooms list. Set or change it in a small terminal, where it's never echoed.
- **Rooms**: what's on, who's in (from this PC, your tailnet or the internet; on camera or voice), and **Kick** (out for 10 minutes; click twice).
- **Every room**: video calls, voice chat, chat, uploads, visitors from the internet, whether your tailnet skips the password, people per room, cameras per call. The server enforces them, so a page can't get round them.
- **Library folders**: the only folders Sang serves. Add one with Omarchy's folder chooser; the web page can't browse or add any.
- **Open Sang**, **Copy link** (right-click the icon does that too), **Restart**.

There's no play or pause here on purpose: that belongs to the people watching.

## How it works

The plugin has no logic of its own. Every switch runs Sang's own `sang` command (`bin/sang` in the Sang repo), the same one you'd type in a terminal, with argument lists and never a shell. So the card, the terminal and the server always agree.

## Install

1. Install Sang and link its command where the plugin looks for it:

   ```bash
   git clone https://github.com/hardik88t/sang ~/sang && cd ~/sang
   npm ci
   cp .env.schema .env   # then fill in what you need; see Sang's README
   ln -s ~/sang/bin/sang ~/.local/bin/sang
   sang setup && sang on
   ```

2. Add the plugin and put it on the bar:

   ```bash
   omarchy plugin add https://github.com/hardik88t/sang-omarchy
   omarchy bar put hardik88t.sang
   ```

Options, in `~/.config/omarchy/shell.json` or with `omarchy bar set hardik88t.sang <key> <value>`:

| key | default | |
| --- | --- | --- |
| `command` | `~/.local/bin/sang` | where `sang` is |
| `count` | `true` | show how many people are in next to the icon |

A keybinding can open the card: `omarchy-shell shell toggle hardik88t.sang`.

To try the card without a server, point it at the demo: `omarchy bar set hardik88t.sang command "$PWD/docs/demo-sang"`.

## Develop

Edit the QML, then copy it into `~/.config/omarchy/plugins/hardik88t.sang/` (a symlink there isn't loaded). Check it with:

```bash
omarchy plugin validate ~/.config/omarchy/plugins/hardik88t.sang
omarchy agent look plugin ~/.config/omarchy/plugins/hardik88t.sang
```

Everything shown comes from other people (room and person names, film titles), so text goes through `PlainLabel`, which never reads markup.

## License

MIT
