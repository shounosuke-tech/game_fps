# 素材の記録

| ファイル | 内容 | 出典 | ライセンス | AI生成 | 使用箇所 |
|---|---|---|---|---|---|
| `assets/textures/placeholder_wall.png` | 仮の壁 | 自作（AIが書いたスクリプトで描画） | 自社 | あり | 試験用の部屋 |
| `assets/textures/placeholder_floor.png` | 仮の床 | 同上 | 自社 | あり | 試験用の部屋 |
| `assets/sprites/placeholder_*.png` | 仮の銃、発射炎、的、撃つ敵 (熊)、殴る敵 (ウサギ)、敵の弾、気付きの印、回復の瓶、弾の箱、スキルの印2種、対戦の相手 (マネキン人形)、対戦の銃5種の手元の絵と床の絵、素手の拳 | 自作（AIが書いた `tools/generate_placeholders.gd` で描画） | 自社 | あり | 武器、試験用の的、敵、拾う物、スキルの台、対戦の相手 |
| `assets/sounds/placeholder_*.wav` | 仮の効果音29種 (対戦の銃5種の発射音、ポンプ、ボルト、殴る、蹴るを含む) | 自作（AIが書いた `tools/generate_placeholders.gd` で合成） | 自社 | あり | 武器、敵、プレイヤー、死亡とクリアの画面、出口、対戦の銃と素手 |
| （ファイルなし） | 画面の文字 | Windows に入っている MS ゴシックを仮に使用。ゲームには同梱しない | 販売前に、商用利用できるドットフォントへ差し替える | なし | 死亡とクリアの画面、出口 |
| `addons/godotsteam/` | GodotSteam GDExtension 4.24 (Steamworks SDK 1.65)。Steam の部屋、招待、中継通信 (SteamMultiplayerPeer)。Windows 64bit 用だけを入れた | https://codeberg.org/godotsteam/godotsteam/releases/tag/v4.24-gde | MIT (`addons/godotsteam/license.md`)。配布するゲームに著作権表示と許諾文を含める | なし | 対戦の Steam の部屋 |
| `addons/godotsteam/win64/steam_api64.dll` | Steam の API (Valve の Steamworks SDK の再配布用ファイル。GodotSteam に同梱) | Valve | Steamworks SDK Access Agreement。Steam で配布するゲームに同梱してよい | なし | 同上 |
