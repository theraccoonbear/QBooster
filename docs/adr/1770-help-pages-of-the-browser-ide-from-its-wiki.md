# ADR-1770: The browser IDE fetches a help page from the IDE's wiki when a person opens it, and at no other time

- **Status:** Accepted
- **Date:** 2026-12-30
- **Related:** #770, #767, #708, #342; ADR-1711 (the command service, amended), ADR-1767 (the help files are not published, amended), ADR-1811 (the checks in Firefox)

## Context

The help files of the QB64-PE IDE are not on the Pages site, because their terms are not known (ADR-1767). The IDE has a mechanism of its own for a page that it does not have: it downloads the page from its wiki when a person opens it, and keeps it.

Read in `source/ide/wiki/wiki_methods.bas` of 4.5.0:

- `Wiki$` (line 27) looks for the page in `internal/help` and otherwise calls `wikiDLPage$` (line 1152). The answer is the wiki's edit page, `index.php` with `action=edit`, in HTML; the IDE takes the text out of its field `wpTextbox1`.
- Without `_OPENCLIENT` it uses `curl` through `SHELL`: `curl --version`, then `curl --silent --retry 3 -o FILE URL`, always with https.
- The same code renews all pages ("Update All Pages"). `Help_Recaching` tells the two apart.

Seen on 2026-12-30 with one request, not from a page: the wiki answers such a request with 200 and `access-control-allow-origin: *`, so a page of another site may read the answer.

## Decision

1. **The command service answers the two `curl` commands with `fetch`** (`tools/web-ide/help.mjs`). It writes the answer into the file that the command names, byte for byte, and the IDE does the rest as on a desktop. `_OPENCLIENT` in the browser (#342) would be more work and would need the same rules.
2. **Only the wiki.** Before each page the IDE says what its wiki's address is, by the insertion that skips the three tries of a network that a page does not have (ADR-1711). An address that is not under it is not fetched; like every other command that nothing serves, it is shown on the page. The wiki is the one that the IDE's own setting names: with another address there, that one is asked, by the same rules.
3. **Only what a person opens.** Nothing is asked before that, and Update All Pages asks for nothing and says why: hundreds of pages would be asked for at once by one press. The IDE says with the address whether it renews its pages, and the page fetches only when it does not.
4. **No more than needed is sent:** no credentials and no referrer. The browser adds the site's origin, as to every other site. A redirect is not followed, as `curl` does not follow one without `-L`.
5. **15 seconds for one opening.** Opening a page can need several, one after the other, and they have this time together. A page belongs to the opening of the one before it when it is asked for within a second after that one ended and nothing was pressed or touched in between.
6. **4 MB for one page.** The answer is read in parts, and no further than that. The text of a page is some 25 KB.
7. **What goes wrong is said twice:** the IDE has its own message in the help window, and the page's box has the reason and the wiki's address, below any message that was not closed. While the IDE's own source is loading (ADR-1929) the box keeps the progress and Stop of the load, and has the reason after it.
8. **A page is kept as the IDE keeps it, in `internal/help`, for the visit only.** The browser does not keep that folder (ADR-1067). A page that stayed for longer would grow old without a sign of it, and Update All Pages, the IDE's way to renew them, does nothing here. One more request at the next visit costs less.
9. **We publish no help text.** It is in no file of the site and in no artifact, log or screenshot of CI. The checks never ask the real wiki: in them every request with https goes to a stand-in on the same machine, whose texts are our own.

The start page says where the help comes from and what the wiki gets to see.

## Consequences

- The help depends on the wiki: on its being there, on that header and on the form of its edit page. When one of them changes, the IDE shows its message for a failed download, and the rest of the IDE is not affected.
- The wiki sees the network address of who opens a page, and which page. Nothing of ours is between the two.
- Without a network there is no help.
- The IDE waits while a page is fetched, as on a desktop, up to the 15 seconds. The page has no Stop for it.

## Alternatives

- **`api.php`**, which gives the text without HTML. The IDE looks for the field of the edit page, so its source would have to change.
- **Keeping the pages across visits.** The folder would join those that the browser keeps. It would save requests, but see decision 8.
- **Publishing the help files.** Waits for their terms (#767).

## Evidence

- `scripts/web-ide-help-test.mjs`, under node, run by `scripts/web-ide-unsaved-test.sh`: which addresses are the wiki's, what a request carries, each failure, the longest answer, and which pages have a time limit together.
- `scripts/web-ide-test.mjs`, `help` and, by touch on a phone's layout, `phonehelp`, in Chrome (job `web-ide`) and in Firefox (job `web-firefox`): a page opens with the stand-in's text and is not asked for again; nothing is asked before, nor for Update All Pages; a wiki that is not there, answers with an error, has no such header, leads elsewhere, stops halfway or stays silent; then the page that failed opens, and Contents Page.
