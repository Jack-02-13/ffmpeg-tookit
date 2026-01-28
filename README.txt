## Download
Get the Windows binary from the **Releases** page.


FFmpeg Toolkit v1.0.0 (Windows 10/11) 
﻿FFmpeg Toolkit (Windows 10/11) - 小白也能用 / 可離線使用

資料夾結構
FF-TOOLKIT\
  ffmpeg\
    bin\ffmpeg.exe
  tools\
    img2video.ps1
    add_audio.ps1
    mute.ps1
    loop.ps1
    compress.ps1
    shorts.ps1
  run.bat
  README.txt

快速開始（最簡單的方法）
1. 確認 ffmpeg 已放好（本工具包已內建）
2. 雙擊 run.bat
3. 依照選單輸入 1~6

如果 run.bat 不能雙擊：
- 先用 PowerShell 在資料夾內輸入：
  .\run.bat
- 如果仍失敗，請確認 run.bat 是否被系統封鎖（右鍵 → 內容 → 解除封鎖）

使用教學（選單 1~6）

1) img2video  圖片 → 影片
- 輸入圖片資料夾（可拖曳）
- 支援檔名：00001.png / 1.png / frame_00001.png / ._00001_.png
- 可輸入 fps 或「總秒數」
  例如：20 張圖、總秒數 5 → fps = 4
- 輸出 mp4，H.264 + yuv420p（手機可播）

2) add_audio  影片 + 音訊
- 輸入 mp4 影片 + mp3 音訊
- 音訊會自動裁切到影片長度（-shortest）

3) mute  移除音訊
- 輸入 mp4
- 輸出無聲 mp4

4) loop  無縫循環
- 影片最後 N 秒 + 開頭 N 秒 交疊淡入淡出
- 視訊使用 xfade，音訊使用 acrossfade
- **注意：交疊時會短暫看到疊影，這是正常現象**
- 想要更自然：把 N 設小（例如 0.05~0.2）
- 也可選擇不處理音訊（Y/N）

5) compress  壓縮影片
- H.264 + CRF（預設 23，數值越小畫質越好、檔案越大）
- preset medium

6) shorts  輸出 Shorts 規格
- 1080x1920、9:16、30fps
- 如果來源不是 9:16，會自動加黑邊（不裁切）

常見問題排除

Q1. 找不到 FFmpeg
- 請確認 ffmpeg.exe 有放到：FF-TOOLKIT\ffmpeg\bin\ffmpeg.exe

Q2. img2video 變成秒數不對
- 請檢查你輸入的是 fps 還是總秒數
- 例：20 張 / 5 秒 = 4 fps

Q3. loop 看起來像兩個畫面疊在一起
- 正常，因為是 crossfade 交疊
- 請把交疊秒數 N 調小，例如 0.05 或 0.1

Q4. 路徑有空白或中文會出錯
- 請用拖曳檔案/資料夾進視窗
- 會自動處理路徑

Q5. PowerShell 出現「找不到 run.bat」
- 請用：.\run.bat

測試建議（快速驗收）
- img2video：20 張圖，總秒數 5 → 應輸出約 5 秒影片
- add_audio：10 秒影片 + 30 秒音訊 → 輸出 10 秒影片
- mute：輸出無聲影片
- loop：交疊 0.1 秒，視覺自然
- compress：檔案變小
- shorts：輸出 1080x1920 直式影片

