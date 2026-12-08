class_name StageSettings
extends Resource
## ステージの進行に関わる数値。config/stage_settings.tres をエディタで開いて調整する。

## 倒れてから自動で再開するまでの時間 (秒)
@export_range(0.2, 5.0, 0.1) var auto_restart_time: float = 1.6
## 倒れた後、クリックで再開できるようになるまでの時間 (秒)。撃ち合い中の連打で飛ばさないため
@export_range(0.0, 2.0, 0.05) var click_restart_delay: float = 0.5
## 画面に出す案内を表示する時間 (秒)
@export_range(0.5, 10.0, 0.5) var hint_time: float = 2.0
