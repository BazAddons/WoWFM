# WoW FM

Type `/wowfm` to open the receiver. Pick a station, use Mix to shuffle across presets, or explore the guide for stories and talk shows. Close the panel to keep listening. Use the power button to stop and restore game music.

## Installation

Extract the packaged WoWFM folder into Interface/AddOns with the game closed. The file WoWFM.toc belongs immediately inside WoWFM. This edition includes its audio. No streaming service or separate player is needed.

## Fonts

Choose heading and text fonts independently in Receiver settings. Registered SharedMedia fonts appear automatically. Older Doris PP selections fall back to WoW default when the font is unavailable.

## Audio

Original WoW FM code is licensed under MIT. Original programming produced with Suno for songs and ElevenLabs for spoken performances. The license in Libs applies to BazSettings. Audio and artwork are separate assets.

## Releases

Push the tested receiver to master and wait for the Package and Release preview to pass. The preview packages the addon, checks the destination and runs a clean install test. It does not upload the package.

To publish, configure the Actions secret `CF_API_KEY` for this repository and push a matching version tag such as `v002` on the verified commit. The tag must match WoWFM.toc. BigWigs uses the project ID 1872261 for [WoW FM](https://www.curseforge.com/wow/addons/wow-fm) and reads CHANGELOG.md for the release notes. The built-in GitHub token handles the GitHub release. Version v001 was submitted manually and is blocked from repeat publication.
