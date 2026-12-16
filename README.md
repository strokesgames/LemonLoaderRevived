# LemonLoaderRevived

LemonLoaderRevived is a fork of [LemonLoader](https://github.com/LemonLoader/MelonLoader) that aims to fix existing issues, update outdated dependencies and improve compatibility with newer versions of Unity, Android and Meta Quest.

The main goal is to get LemonLoader working properly again while keeping compatibility with existing mods wherever possible.

The project is still in development, so some games and Unity versions may have issues.

## Why this fork exists

LemonLoader (the Android/Quest port of [MelonLoader](https://github.com/LavaGang/MelonLoader)) hasn't had a release since 0.6.5.1 in March 2025. Since then a bunch of people have hit the same problems: games stuck on the loading screen, installs that wipe OBB files, crashes on newer Unity versions. Some fixes did land in the upstream forks afterwards, but they never made it into a build anyone could download.

This repo puts the loader and the installer in one place, makes them build from a clean checkout and ships those fixes.

## What's different from LemonLoader

Loader:
- Actually builds from a clean clone. The upstream 0.6.X branch was missing four submodules (JNISharp, HarmonyX, Il2CppInterop, Cpp2IL) and had a stale project in the solution. They're now pinned to the commits the last official release was built from.
- Il2CppInterop updated to the latest LemonLoader fork, which includes upstream fixes for Unity 6 (duplicate types on 6.4+, protected memory pages on Unity 6 modules) and a fix for stripping crashes.
- JNISharp updated with the upstream JNI reference fix.
- SSL certificate fix from upstream (HTTPS from mods now finds the Android CA store).
- Fixed MelonLoader's Il2CppInterop patches for the newer AsmResolver API.

Installer:
- Doesn't move OBBs out of the way unless every file was copied and size-checked, and checks free space first. The old copy script could delete OBBs after a failed copy.
- Stops before uninstalling the game if the OBB backup fails.
- App data backups are checked (file count) and kept in a timestamped folder. Before, the next patch run would delete the previous backup.
- Patches the APK before touching anything on the device, so a failed patch no longer leaves OBBs moved.
- If installing the patched APK fails after the uninstall, it tries to reinstall the original APKs.
- The on-device installer now warns that Android will delete the game's data and OBBs on uninstall, since it can't back them up itself.
- Downloads the runtime from this repo's releases (prereleases included), verifies its SHA-256 and falls back to a pinned version if the GitHub API is rate limited.
- Uses its own app ID, so it can be installed next to the original installer.

## Download

Grab the latest build from [Releases](https://github.com/strokesgames/LemonLoaderRevived/releases).

- `LemonLoaderRevived-<version>-Installer-Windows-x64.zip`: the PC installer. Patches games on your Quest over USB (ADB). Recommended, since it can back up OBBs and save data.
- `LemonLoaderRevived-<version>-Installer-Android.apk`: the on-device installer.
- `melon_data.zip`: the loader runtime. The installers download this automatically, you don't need it unless you're patching by hand.
- `LemonLoaderRevived-<version>-native-arm64-v8a.zip`: just the native libraries, for debugging.

## Installing

PC installer (Quest):
1. Enable developer mode on your headset and plug it in. Accept the USB debugging prompt in the headset.
2. Extract the Windows zip and run `MelonLoader.Installer.App.exe`.
3. Select your device, pick the game and hit Patch.
4. Leave the headset plugged in until it says it's done. Large games take a while because the OBBs get moved twice.
5. If you see "App data can't be restored automatically", copy the backup it shows back to `/sdcard/Android/data/<package>` after launching the game once.

On-device installer:
1. Install the APK (for example with SideQuest or `adb install`).
2. Open it, grant the permissions it asks for, pick a game and patch.
3. Read the warning before it uninstalls the game. If the game uses OBB files, back them up first or use the PC installer.

Mods go in `/sdcard/MelonLoader/<package name>/Mods`. Logs are in `/sdcard/MelonLoader/<package name>/MelonLoader/Latest.log`.

## Supported platforms

- ARM64 Android (Meta Quest 2/3/3S/Pro, ARM64 phones)
- IL2CPP games only. Mono games aren't supported on Android.
- 32-bit (armeabi-v7a) games aren't supported.

## Tested Unity versions

Nothing has been tested on hardware yet for this fork. Builds are checked in CI, but I haven't confirmed that any game launches with them. If you try it, please open an issue with the game, Unity version, device and whether it worked.

Unity 2019.4 to 6000.x are the targets. Older LemonLoader worked on some 2019-2022 games.

## Mod compatibility

Namespaces, assembly names and the mod API are unchanged, so existing LemonLoader mods (and MelonLoader 0.6 mods that don't depend on desktop-only stuff) should load the same way they did before. Mods built against MelonLoader 0.7 are not supported.

## Known issues

- Not tested on a physical headset yet.
- The .NET runtime and libdobby in the package are prebuilt binaries taken from LemonLoader 0.6.5.1. They aren't rebuilt from source here yet.
- Cpp2IL was updated for newer IL2CPP metadata (Unity 6), but generation on those versions hasn't been tested on a game yet.
- The on-device installer can't back up OBBs or save data. Use the PC installer for games that have OBBs.
- Save data restore is still manual.

## Troubleshooting

- Stuck on the loading dots: check that `/sdcard/Android/obb/<package>` still has the game's OBB files (`adb shell ls -la /sdcard/Android/obb/<package>`). If it's empty, reinstall the game from the store and patch again with the PC installer.
- "Failed to download the LemonLoaderRevived runtime": usually no internet or GitHub being blocked. The installer falls back to a pinned release if the GitHub API is rate limited.
- Game crashes on launch: grab `Latest.log` and `adb logcat` output and open an issue.
- To undo a patch, use the Restore button in the installer. It reinstalls the original APKs it backed up.

## Building from source

Requirements:
- Windows with Visual Studio 2022 (MSBuild, needed for the net35 projects)
- .NET 9 SDK (main build) and .NET 8 SDK 8.0.3xx (MonoMod and the installer pin it)
- Rust (stable), the `aarch64-linux-android` target, [cargo-ndk](https://github.com/bbqsrc/cargo-ndk) and the Android NDK
- For the installer: the .NET MAUI workload (`dotnet workload install maui-android maui-windows`) and JDK 17

```
git clone --recursive https://github.com/strokesgames/LemonLoaderRevived.git
cd LemonLoaderRevived

# MonoMod has to be built first, HarmonyX references its output
dotnet build External/MonoMod/src/MonoMod.RuntimeDetour/MonoMod.RuntimeDetour.csproj -c Release
dotnet build External/MonoMod/src/MonoMod.Patcher/MonoMod.Patcher.csproj -c Release

# managed loader -> Output/Release/MelonLoader
msbuild MelonLoader.sln -restore -p:Configuration=Release

# native libs -> jniLibs/arm64-v8a
cargo ndk -t arm64-v8a -o ./jniLibs build --release

# installer
dotnet publish Installer/App/MelonLoader.Installer.App.csproj -f net8.0-android -c Release
```

`tools/package-runtime.sh` puts everything together into `melon_data.zip`. [.github/workflows/build.yml](.github/workflows/build.yml) does the whole thing and is what releases are built with.

## Contributing

Issues and PRs are welcome. Please include logs, the device, the game and its Unity version with bug reports. Try to keep changes small and focused, and don't change public mod APIs unless there's no other way.

## Credits

This is built on top of a lot of other people's work:
- [LemonLoader](https://github.com/LemonLoader) by [TrevTV](https://github.com/TrevTV) and contributors, the Android port this fork is based on, along with its installer.
- [MelonLoader](https://github.com/LavaGang/MelonLoader) by [LavaGang](https://github.com/LavaGang).
- [Il2CppInterop](https://github.com/BepInEx/Il2CppInterop) (BepInEx), [Cpp2IL](https://github.com/SamboyCoding/Cpp2IL) (SamboyCoding), [HarmonyX](https://github.com/BepInEx/HarmonyX), [MonoMod](https://github.com/MonoMod/MonoMod), [QuestPatcher](https://github.com/Lauriethefish/QuestPatcher).

Original LemonLoader credits, from its README:
- [SirCoolness](https://github.com/SirCoolness)
  - Made the original version of Lemon which gave me a major starting place.
  - Spent a lot of time helping me being stupid when compiling stuff and answering various questions :P
  - Hosts all of the Unity dependencies the installer uses
  - Wrote the Mono garbage collection fix I ported for use with the .NET Runtime.
- [Fadenfire](https://github.com/Fadenfire) - Implemented partial ARM64 support into MonoMod, allowing Harmony to work. 
- [RinLovesYou](https://github.com/RinLovesYou) - Helped me with various Rust/Bootstrap stuff
- [Someone Somewhere](https://github.com/someonesomewheredev/) - Helped me with various things
- [SamboyCoding](https://github.com/SamboyCoding) - Helped me with various things
- [Parzival](https://github.com/Parzival-3141/) - Helped me with various things
- [zCubed](https://github.com/zCubed3/) - Helped me with various things
- [doge15567](https://github.com/doge15567) - Testing

## License

The loader is licensed under the Apache License 2.0, see [LICENSE.md](LICENSE.md) and [NOTICE.txt](NOTICE.txt).
The installer (`Installer/`) is licensed under the GPL-3.0, see [Installer/LICENSE](Installer/LICENSE) and [Installer/README.md](Installer/README.md) for its third-party credits.

MelonLoader is licensed under the Apache License, Version 2.0. See [LICENSE](https://github.com/LavaGang/MelonLoader/blob/master/LICENSE.md) for the full License.

Third-party Libraries used as Source Code and/or bundled in Binary Form:
- [Dobby](https://github.com/jmpews/Dobby) is licensed under the Apache License, Version 2.0. See [LICENSE](https://github.com/jmpews/Dobby/blob/master/LICENSE) for the full License.
- [dobby-rs](https://github.com/RinLovesYou/dobby-rs) is licensed under the Apache License, Version 2.0. See [LICENSE](https://github.com/RinLovesYou/dobby-rs/blob/master/LICENSE) for the full License.
- [dobby-sys](https://github.com/RinLovesYou/dobby-sys) is licensed under the Apache License, Version 2.0. See [LICENSE](https://github.com/RinLovesYou/dobby-sys/blob/master/LICENSE) for the full License.
- [unity-rs](https://github.com/RinLovesYou/unity-rs) is licensed under the Apache License, Version 2.0. See [LICENSE](https://github.com/RinLovesYou/unity-rs/blob/master/LICENSE.txt) for the full License.
- [Mono](https://github.com/Unity-Technologies/mono) is licensed under multiple licenses. See [LICENSE](https://github.com/Unity-Technologies/mono/blob/unity-master/LICENSE) for full details.
- [HarmonyX](https://github.com/BepInEx/HarmonyX) is licensed under the MIT License. See [LICENSE](https://github.com/BepInEx/HarmonyX/blob/master/LICENSE) for the full License.
- [MonoMod](https://github.com/MonoMod/MonoMod) is licensed under the MIT License. See [LICENSE](https://github.com/MonoMod/MonoMod/blob/master/LICENSE) for the full License.
- [Mono.Cecil](https://github.com/jbevain/cecil) is licensed under the MIT License. See [LICENSE](https://github.com/jbevain/cecil/blob/master/LICENSE.txt) for the full License.
- [Newtonsoft.Json](https://github.com/JamesNK/Newtonsoft.Json) is licensed under the MIT License. See [LICENSE](https://github.com/JamesNK/Newtonsoft.Json/blob/master/LICENSE.md) for the full License.
- [TinyJSON](https://github.com/pbhogan/TinyJSON) is licensed under the MIT License. See [LICENSE](https://github.com/LavaGang/MelonLoader/blob/master/MelonLoader/TinyJSON/LICENSE.md) for the full License.
- [Tomlet](https://github.com/SamboyCoding/Tomlet) is licensed under the MIT License. See [LICENSE](https://github.com/SamboyCoding/Tomlet/blob/master/LICENSE) for the full License.
- [AsmResolver](https://github.com/Washi1337/AsmResolver) is licensed under the MIT License. See [LICENSE](https://github.com/Washi1337/AsmResolver/blob/master/LICENSE.md) for the full License.
- [SharpZipLib](https://github.com/icsharpcode/SharpZipLib) is licensed under the MIT License. See [LICENSE](https://github.com/LavaGang/MelonLoader/blob/master/MelonLoader/SharpZipLib/LICENSE.txt) for the full License.
- [Semver](https://github.com/maxhauser/semver) is licensed under the MIT License. See [LICENSE](https://github.com/maxhauser/semver/blob/master/License.txt) for the full License.
- [UnityEngine.Il2CppAssetBundleManager](https://github.com/LavaGang/UnityEngine.Il2CppAssetBundleManager) is licensed under the Apache License, Version 2.0. See [LICENSE](https://github.com/LavaGang/UnityEngine.Il2CppAssetBundleManager/blob/master/LICENSE.md) for the full License.
- [UnityEngine.Il2CppImageConversionManager](https://github.com/LavaGang/UnityEngine.Il2CppImageConversionManager) is licensed under the Apache License, Version 2.0. See [LICENSE](https://github.com/LavaGang/UnityEngine.Il2CppImageConversionManager/blob/master/LICENSE.md) for the full License.
- [Illusion Plugin Architecture](https://github.com/Eusth/IPA) is licensed under the MIT License. See [LICENSE](https://github.com/Eusth/IPA/blob/master/LICENSE) for the full License.
- [MuseDashModLoader](https://github.com/mo10/MuseDashModLoader) is licensed under the MIT License. See [LICENSE](https://github.com/mo10/MuseDashModLoader/blob/master/LICENSE) for the full License.
- [mgGif](https://github.com/gwaredd/mgGif) is licensed under the MIT License. See [LICENSE](https://github.com/gwaredd/mgGif/blob/main/LICENSE) for the full License.
- [AssetsTools.NET](https://github.com/nesrak1/AssetsTools.NET) is licensed under the MIT License. See [LICENSE](https://github.com/nesrak1/AssetsTools.NET/blob/master/LICENSE) for the full License.
- [AssetRipper.VersionUtilities](https://github.com/AssetRipper/VersionUtilities) is licensed under the MIT License. See [LICENSE](https://github.com/AssetRipper/VersionUtilities/blob/master/License.md) for the full License.
- Steam Library, VDF, and ACF Parsing from [SteamFinder.cs](https://github.com/Umbranoxio/BeatSaberModInstaller/blob/master/BeatSaberModManager/Dependencies/SteamFinder.cs) by [Umbranoxio](https://github.com/Umbranoxio) and [Dalet](https://github.com/Dalet).
- [bHapticsLib](https://github.com/HerpDerpinstine/bHapticsLib) is licensed under the MIT License. See [LICENSE](https://github.com/HerpDerpinstine/bHapticsLib/blob/master/LICENSE.md) for the full License. 
- [IndexRange](https://github.com/bgrainger/IndexRange) is licensed under the MIT License. See [LICENSE](https://github.com/bgrainger/IndexRange/blob/master/LICENSE) for the full License.  
- [ValueTupleBridge](https://github.com/OrangeCube/MinimumAsyncBridge) is licensed under the MIT License. See [LICENSE](https://github.com/OrangeCube/MinimumAsyncBridge/blob/master/LICENSE) for the full License.  
- [WebSocketDotNet](https://github.com/SamboyCoding/WebSocketDotNet) is licensed under the MIT License. See [LICENSE](https://github.com/SamboyCoding/WebSocketDotNet/blob/master/LICENSE) for the full License.
- [Pastel](https://github.com/silkfire/Pastel) is licensed under the MIT License. See [LICENSE](https://github.com/silkfire/Pastel/blob/master/LICENSE) for the full License.
- [Il2CppInterop](https://github.com/BepInEx/Il2CppInterop) is licensed under LGPLv3 License. See [LICENSE](https://github.com/BepInEx/Il2CppInterop/blob/master/LICENSE) for the full License.
- [.NET Runtime](https://github.com/dotnet/runtime) is licensed under the MIT License. See [LICENSE](https://github.com/dotnet/runtime/blob/main/LICENSE.TXT) for full License.
- [Cpp2IL](https://github.com/SamboyCoding/Cpp2IL) is licensed under the MIT License. See [LICENSE](https://github.com/SamboyCoding/Cpp2IL/blob/master/LICENSE) for the full License.
- [OpenSSL](https://github.com/openssl/openssl) is licensed under the Apache License, Version 2.0. See [LICENSE](https://github.com/openssl/openssl/blob/master/LICENSE.txt) for the full License.
- [JNISharp](https://github.com/WarrenUlrich/JNISharp) is licensed under the MIT License. See [LICENSE](https://github.com/WarrenUlrich/JNISharp/blob/master/LICENSE) for the full License.

External Libraries and Tools that are downloaded and used at Runtime:
- Unity Runtime Libraries from [Unity-Runtime-Libraries](https://github.com/LavaGang/Unity-Runtime-Libraries) are part of Unity Software.
Their usage is subject to [Unity Terms of Service](https://unity3d.com/legal/terms-of-service), including [Unity Software Additional Terms](https://unity3d.com/legal/terms-of-service/software).

See [MelonLoader Wiki](https://melonwiki.xyz/#/credits) for the full Credits.

MelonLoader is not sponsored by, affiliated with or endorsed by Unity Technologies or its affiliates.  
"Unity" is a trademark or a registered trademark of Unity Technologies or its affiliates in the U.S. and elsewhere.
