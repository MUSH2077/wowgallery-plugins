# trace.moe 0.1.3 · 源码来源

提交图片，使用可选的个人密钥与裁边选项，解析集数、时间和来源链接。

参考了[固定版接口说明](https://github.com/soruly/trace.moe-api/blob/1b64f4b8ceca8b9e3b4cbe7f6479603e61bff2b6/docs/docs.md) 和 [服务条款](https://github.com/soruly/trace.moe-api/blob/1b64f4b8ceca8b9e3b4cbe7f6479603e61bff2b6/docs/terms.md)。上游服务实现为 MIT 许可。这里仅按协议编写 Dart 请求和响应映射，不附服务源码、动画帧或返回媒体。

固定版条款对商业使用和转售另有明确限制。服务额度和媒体展示需独立核对。已完成匿名双裁边模式实网验收。

按[相似度说明](https://github.com/soruly/trace.moe-api/blob/2e1c217c5c48a802459e41c03ead7307dcb971a1/docs/docs.md)标记低于 0.9 的候选，保留原分值和集数。服务端裁边不保证去除黑边。可先在宿主手动裁剪，插件不自动改变模式或追加请求。空值沿用匿名模式，异常密钥在上传前拒绝。

源码许可与服务使用范围分别适用。参见 [NOTICE](../NOTICE)。

A score below 0.9 is marked as low similarity. Scores and episode details remain visible. Crop black bars before submitting when possible. The plugin never resubmits automatically or changes the selected border mode.

运行离线回归时，将 `WOWGALLERY_EXAMPLE` 设为此插件目录的绝对路径，在宿主 `client/` 运行 `flutter test <plugins-repo>/examples/tracemoe_search_test.dart`。测试只使用模拟调用。

For offline regression tests, set `WOWGALLERY_EXAMPLE` to the absolute plugin directory and run `flutter test <plugins-repo>/examples/tracemoe_search_test.dart` from the host `client/`. All host responses are synthetic.
