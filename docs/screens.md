# Sidewave iOS screen index

The [hosted Figma file](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave) contains sections 01–10. For sections 01–12, open the LiveEventsView component in Floot, choose **Download .fig** and import it into Figma. The export includes sections 11 and 12, a screen index and revised avatar spacing.

Sections 13–22 document Flutter implementation states. For the nine new views in section 15, see [Library organization](phase14.md). The seven player views in section 16 are described in [Listening experience](phase15.md). The eight session and friend views in section 17 are described in [Collaborative listening](phase16.md). See [Messaging](phase17.md) for the eight messaging and notification views in section 18. Section 19 covers nine [music discovery](phase18.md) views. Section 20 adds 11 [podcast and audiobook views](phase19.md). Section 21 adds 13 [artist views](phase20.md). Section 22 adds 14 [social listening views](phase21.md). The Flutter index now contains 234 states.

Each of the first twelve sections contains twelve 393 × 852 pt frames. The count includes interaction states, overlays and empty screens. Sections 01–09 cover the original prototype and live events. Sections 10–12 are implemented in Flutter and the Floot preview. The [interaction guide](remaining-flows.md) lists entry points for those 36 frames. The dates, venues and prices are examples. These designs follow the Sidewave catalog and the supplied category list. The original January reference archive was unavailable for a frame-by-frame comparison.

The [Phase 11 review](phase11.md) includes large-text comparisons and the [Phase 10 guide](phase10.md) covers the new controls. The [Phase 9 review](phase9.md) maps this entire index to Flutter routes and includes instructions for recreating the captures. Some names describe interaction states on a shared route.

## [01 · Getting started](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=3-147)

- 01.01  [Welcome](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=3-154)
- 01.02  [Guided tour](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=3-205)
- 01.03  [Profile name](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=3-256)
- 01.04  [Name validation](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=3-302)
- 01.05  [Choose artists](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=3-348)
- 01.06  [Artist search](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=3-418)
- 01.07  [Artists selected](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=3-471)
- 01.08  [Choose podcasts](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=3-553)
- 01.09  [Podcasts selected](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=3-687)
- 01.10  [Preparing your mix](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=3-825)
- 01.11  [Setup complete](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=3-873)
- 01.12  [No artist matches](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=3-916)

## [02 · Home & music](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-714)

- 02.01  [For you](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-721)
- 02.02  [Music](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-986)
- 02.03  [Podcasts](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-1251)
- 02.04  [Mini player](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-1363)
- 02.05  [Following](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-1659)
- 02.06  [Following • empty](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-1856)
- 02.07  [Release details](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-1917)
- 02.08  [Add to playlist](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-2035)
- 02.09  [Share release](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-2188)
- 02.10  [Artist profile](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-2339)
- 02.11  [Share artist](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-2459)
- 02.12  [Similar artists](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-2596)

## [03 · Search & discovery](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-2690)

- 03.01  [Search](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-2697)
- 03.02  [Artist directory](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-2937)
- 03.03  [Podcast directory](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-3051)
- 03.04  [Music results](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-3226)
- 03.05  [Podcasts & episodes](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-3367)
- 03.06  [Episodes only](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-3485)
- 03.07  [No matches](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-3603)
- 03.08  [Recent searches](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-3664)
- 03.09  [Clear searches](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-3763)
- 03.10  [Empty history](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-3869)
- 03.11  [Artist filter](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-3928)
- 03.12  [Podcast topic](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-4002)

## [04 · Podcasts](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-4081)

- 04.01  [Podcast show](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-4088)
- 04.02  [About the show](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-4203)
- 04.03  [Similar shows](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-4279)
- 04.04  [Find an episode](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-4388)
- 04.05  [No episode matches](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-4490)
- 04.06  [Share show](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-4576)
- 04.07  [Episode details](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-4716)
- 04.08  [Saved episode](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-4801)
- 04.09  [Share episode](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-4886)
- 04.10  [More from this show](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-4996)
- 04.11  [Expanded notes](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-5085)
- 04.12  [Episode unavailable](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=4-5171)

## [05 · Library](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-3961)

- 05.01  [Library](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-3968)
- 05.02  [Empty library](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-4202)
- 05.03  [Saved releases](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-4289)
- 05.04  [Sort saved releases](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-4559)
- 05.05  [Followed artists](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-4864)
- 05.06  [Followed podcasts](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-4947)
- 05.07  [New episodes](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-5077)
- 05.08  [Saved episodes](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-5200)
- 05.09  [Recently played](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-5289)
- 05.10  [Artists • empty](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-5569)
- 05.11  [Saved episodes • empty](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-5628)
- 05.12  [Recently played • empty](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-5685)

## [06 · Playlists](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-5744)

- 06.01  [New playlist](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-5751)
- 06.02  [Empty playlist](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-5834)
- 06.03  [Playlist details](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-5901)
- 06.04  [Add samples](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-6144)
- 06.05  [Saved samples](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-6387)
- 06.06  [Review selection](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-6552)
- 06.07  [Playlist options](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-6691)
- 06.08  [Edit playlist](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-6967)
- 06.09  [Find in playlist](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-7158)
- 06.10  [Rename playlist](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-7389)
- 06.11  [Sample options](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-7640)
- 06.12  [Delete confirmation](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-7896)

## [07 · Player & queue](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-8160)

- 07.01  [Now playing](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-8167)
- 07.02  [Playback paused](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-8248)
- 07.03  [Playback error](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-8328)
- 07.04  [Nothing playing](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-8412)
- 07.05  [Preview queue](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-8454)
- 07.06  [Start the queue](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-8691)
- 07.07  [Queue end](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-8927)
- 07.08  [Reorder queue](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-9118)
- 07.09  [Playback speed](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-9427)
- 07.10  [Faster playback](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-9503)
- 07.11  [Sleep timer](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-9579)
- 07.12  [Timer running](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-9633)

## [08 · Genres & preferences](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-9685)

- 08.01  [Dream pop](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-9692)
- 08.02  [Indie folk](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-9786)
- 08.03  [Electronic](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-9897)
- 08.04  [R&B](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-10008)
- 08.05  [Hip-hop](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-10119)
- 08.06  [Ambient](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-10230)
- 08.07  [Alt rock](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-10341)
- 08.08  [Jazz](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-10452)
- 08.09  [Settings](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-10563)
- 08.10  [Reduced motion](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-10634)
- 08.11  [Edit profile](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-10705)
- 08.12  [Invalid display name](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=5-10750)

## [09 · Live events](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=6-8964)

- 09.01  [Live events](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=6-8971)
- 09.02  [Choose city](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=6-9108)
- 09.03  [February](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=6-9271)
- 09.04  [Following](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=6-9381)
- 09.05  [No shows nearby](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=6-9491)
- 09.06  [Event details](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=6-9570)
- 09.07  [Saved event](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=6-9686)
- 09.08  [Saved events](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=6-9802)
- 09.09  [No saved events](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=6-9883)
- 09.10  [Share event](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=6-9940)
- 09.11  [Artist tour dates](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=6-10073)
- 09.12  [Venue](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=6-10145)

## [10 · People & conversation](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=7-9763)

- 10.01  [Inbox](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=7-9770)
- 10.02  [Chat detail](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=7-9856)
- 10.03  [Public profile](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=7-9938)
- 10.04  [Followers](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=7-10073)
- 10.05  [Following people](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=7-10168)
- 10.06  [Invite collaborators](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=7-10263)
- 10.07  [Comments](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=7-10337)
- 10.08  [Upvoted comment](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=7-10445)
- 10.09  [Report comment](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=7-10553)
- 10.10  [Rate a show](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=7-10691)
- 10.11  [Feedback](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=7-10754)
- 10.12  [Feedback received](https://www.figma.com/design/p2KRMvoPKFBBG6W6D2GKGG/Sidewave?node-id=7-10813)

## 11 · Account & listening

- 11.01  Splash
- 11.02  Sign up
- 11.03  Plan comparison
- 11.04  Membership offer
- 11.05  Billing
- 11.06  Membership confirmed
- 11.07  Notifications
- 11.08  Downloads
- 11.09  Offline error
- 11.10  Listening dashboard
- 11.11  Listening goal
- 11.12  Widgets

## 12 · Creation & sharing

- 12.01  Artist story
- 12.02  Video player
- 12.03  Scan code
- 12.04  Voice recorder
- 12.05  Video recorder
- 12.06  Trim recording
- 12.07  Filters & stickers
- 12.08  Upload a clip
- 12.09  Discovery assistant
- 12.10  Concert calendar
- 12.11  Listening devices
- 12.12  Listening session



## 13 · Personalized listening

Flutter states added in Phase 12, outside the original Figma index.

- 13.01  Home with four recent tracks and Daily Mix
- 13.02  Daily Mix with reasons and playlist controls
- 13.03  Hidden recommendations and individual restore controls
- 13.04  Home with every suggestion hidden and a restore action

## 14 · Search and discovery

Flutter screens added in Phase 13. The trends capture uses a test fixture.

- 14.01  Trending searches and moods
- 14.02  Focus mix
- 14.03  Predictive search
- 14.04  Album filter
- 14.05  Album and track list
- 14.06  Personal playlist search
- 14.07  Paused search history

## 15 · Library organization

- 15.01  Library organizer
- 15.02  Sorting playlists
- 15.03  Smart playlist builder
- 15.04  Playlist actions
- 15.05  Move to folder
- 15.06  Cover picker
- 15.07  Bulk selection
- 15.08  Copy tracks
- 15.09  Smart playlist

## 16 · Listening experience

- 16.01  Now Playing
- 16.02  Timed demo lyrics
- 16.03  Crossfade and equalizer
- 16.04  Weekly listening
- 16.05  Play history summary
- 16.06  Custom timer
- 16.07  End of track

## 17 · Social and collaborative listening

- 17.01  Start a session
- 17.02  Join with code
- 17.03  Host and live reactions
- 17.04  Queue votes
- 17.05  Play next
- 17.06  Listeners and invitations
- 17.07  Friend activity
- 17.08  Accept a playlist

## 18 · Notifications and messaging

- 18.01  Conversation inbox
- 18.02  Shared music in chat
- 18.03  Attachment picker
- 18.04  Playlist copy
- 18.05  Activity inbox
- 18.06  Listening invitations
- 18.07  Notification settings
- 18.08  Join an invited session

## 19 · Music discovery

- 19.01  Made for you
- 19.02  Artists to explore
- 19.03  Mood mixes
- 19.04  Genre radio
- 19.05  Discover Weekly
- 19.06  Song radio
- 19.07  Artist radio
- 19.08  Tune recommendations
- 19.09  Song feedback

## 20 · Podcasts and audiobooks

- 20.01  Listen and continue
- 20.02  Following feed
- 20.03  Saved titles and moments
- 20.04  Offline downloads
- 20.05  Audiobook details
- 20.06  Chapter player
- 20.07  Chapter picker
- 20.08  Playback speed
- 20.09  Sleep timer
- 20.10  Episode player
- 20.11  All bookmarks

## 21 · Advanced artist experience

- 21.01  Artist profile
- 21.02  About the artist
- 21.03  Discography
- 21.04  Singles
- 21.05  Album details
- 21.06  Artist playlist
- 21.07  Merch
- 21.08  Tour tee and size selection
- 21.09  Vinyl details
- 21.10  Wishlist
- 21.11  Artist release alerts
- 21.12  Release inbox
- 21.13  Listening stats

## 22 · Social listening

- 22.01  Listener mixes
- 22.02  Following
- 22.03  Liked mixes
- 22.04  Search results
- 22.05  Featured mix
- 22.06  Share a mix
- 22.07  Listener profile
- 22.08  Edit featured mix
- 22.09  Choose songs
- 22.10  Received invitations
- 22.11  Sent invitations
- 22.12  Invite friends
- 22.13  Choose a role
- 22.14  Friend activity · Friends’ picks
