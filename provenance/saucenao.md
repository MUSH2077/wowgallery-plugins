# SauceNAO 0.1.3 · 源码来源

按用户选择处理匿名网页或个人 API。auto 模式仅在密钥缺失或为空字符串时使用网页。类型错误、空白或包含控制字符的密钥会在上传前被拒绝。显式匿名模式不发送已存密钥。只含一种模式的授权无法覆盖完整插件。API 模式需要用户个人密钥，不提供共享账号或默认密钥。

协议对照 [PicImageSearch 请求定义](https://github.com/kitUIN/PicImageSearch/blob/784713e546273a09aae4b247a8b6f798825efafa/PicImageSearch/engines/saucenao.py) 和[结果模型](https://github.com/kitUIN/PicImageSearch/blob/784713e546273a09aae4b247a8b6f798825efafa/PicImageSearch/model/saucenao.py)。参考项目为 [MIT 许可](https://github.com/kitUIN/PicImageSearch/blob/784713e546273a09aae4b247a8b6f798825efafa/LICENSE)，Copyright (c) 2021 kitUIN。请求构造、响应校验和候选映射由 Dart 实现，没有打包上游库或站点网页。

[隐私与使用条款](https://saucenao.com/legal.html)说明搜索图片和缩略图会短期保存，并规定账号与请求限制。0.1.3 已于 2026-12-24 完成匿名网页与个人 API Key 两种模式的受控实网验收（密钥仅通过 multipart 表单体传递，不写入 URL），并保持各模式独立核对。

0.1.3 在个人 API 的 JSON 解析中同样跳过缺少或为空的 `ext_urls` 行，保留同次响应中的其他有效来源；非列表、超限、畸形链接和非法分数仍报错。0.1.2 只跳过分数有效且两组链接均为空的网页结果行。个人 API、自动选择、站点授权及请求字段未变。

Automatic mode uses the website only for an absent or empty key. Malformed keys stop the request before upload. Explicit anonymous requests omit credentials. Web and API use still require separate service validation.

运行离线回归时，将 `WOWGALLERY_EXAMPLE` 设为此插件目录的绝对路径，在宿主 `client/` 运行 `flutter test <plugins-repo>/examples/saucenao_search_test.dart`。测试只使用模拟调用。

For offline regression tests, set `WOWGALLERY_EXAMPLE` to the absolute plugin directory and run `flutter test <plugins-repo>/examples/saucenao_search_test.dart` from the host `client/`. All host responses are synthetic.
