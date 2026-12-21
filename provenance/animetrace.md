# AnimeTrace 0.1.3 · 源码来源

获取可用模型后向用户所选服务提交图片，返回角色与作品候选。

参考了[官方开发文档](https://www.animetrace.com/api-docs/) 与 [隐私和版权说明](https://www.animetrace.com/zh/copyright/)。[PicImageSearch 的历史实现](https://github.com/kitUIN/PicImageSearch/blob/784713e546273a09aae4b247a8b6f798825efafa/PicImageSearch/engines/anime_trace.py) 为 MIT 许可的协议对照。这里独立实现模型选择和 Dart 结果映射，没有附带 Python 库或角色图。

站方允许个人和商业 API 调用，并单列角色预览版权与规模化调用限制。本插件使用基础识别路径。当前版本线上识别、隐私告知和限流仍需分发验收。

源码许可与服务使用范围分别适用。参见 [NOTICE](../NOTICE)。
