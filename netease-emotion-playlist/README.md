# 网易云音乐情绪播放列表生成器

读取带情绪分数的网易云音乐歌曲数据，按情绪生成播放列表，并输出统计图表与 HTML 报告。

## 项目流程

1. 采集与情绪打分：逐首获取歌单中的歌曲并判断情绪。这部分代码已遗失，歌词原文当时未保存。
2. 歌单与报告生成：读取打分结果，生成歌单、图表和报告，对应 `src/emotion_playlist.py`。

下图是第一阶段当时的运行记录。

![打分过程运行记录](docs/scoring_run.jpg)

## 结果概览

![情绪分析结果](results/emotion_analysis_visualization.png)

本次处理 6827 条歌曲记录。同一首歌可能出现在多个歌单中，按歌曲 ID 去重后约 5272 首，下表按记录数统计。

| 情绪 | 记录数 | 占比 |
|---|---:|---:|
| 爱情 | 2330 | 34.1% |
| 快乐 | 1496 | 21.9% |
| 悲伤 | 1188 | 17.4% |
| 怀旧 | 568 | 8.3% |
| 平静 | 431 | 6.3% |
| 未知 | 359 | 5.3% |
| 激情 | 304 | 4.5% |
| 愤怒 | 151 | 2.2% |

置信度均值 0.519，中位数 0.500。

## 运行方法

```bash
pip install -r requirements.txt

# 用示例打分结果生成歌单和报告
python src/emotion_playlist.py data/sample_scored.csv --dedupe

# 演示打分流程，歌词为虚构示例
python src/score_emotion.py data/demo_lyrics.csv
python src/emotion_playlist.py data/scored.csv
```

处理真实歌曲时，先准备含歌曲ID、歌曲名称、所属歌单的表格，再依次运行 `fetch_lyrics.py`、`score_emotion.py` 和 `emotion_playlist.py`。歌词接口尚未实测。

`fetch_lyrics.py` 和 `score_emotion.py` 是后来重写的简化版本，结果与原版不同。

## 目录结构

- `src/`：源代码
- `docs/`：原始运行记录
- `data/`：示例数据
- `results/playlist_report.html`：可视化报告，下载后用浏览器打开
- `results/emotion_playlists.json`：七类情绪播放列表，每类 20 首
- `results/processing_summary.txt`：处理摘要

## 局限

- 原版歌单没有去重，同一首歌可能重复出现，新代码可用 `--dedupe` 处理。
- 情绪标签由程序自动生成，尚未经过人工标注验证。
- 有 1500 条记录的歌词长度为 0，其中 1265 条仍被赋予了情绪标签，这部分结果需谨慎解读。

## 数据说明

完整数据未随仓库发布。歌曲与歌单信息来自网易云音乐，仅用于学习交流。
