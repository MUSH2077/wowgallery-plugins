# SauceNAO 0.1.2 · 源码来源

按用户选择处理匿名网页或个人 API。auto 模式在未配置密钥时会使用网页。只含一种模式的授权无法覆盖完整插件。API 模式需要用户个人密钥，不提供共享账号或默认密钥。

协议对照 [PicImageSearch 请求定义](https://github.com/kitUIN/PicImageSearch/blob/784713e546273a09aae4b247a8b6f798825efafa/PicImageSearch/engines/saucenao.py) 和[结果模型](https://github.com/kitUIN/PicImageSearch/blob/784713e546273a09aae4b247a8b6f798825efafa/PicImageSearch/model/saucenao.py)。参考项目为 [MIT 许可](https://github.com/kitUIN/PicImageSearch/blob/784713e546273a09aae4b247a8b6f798825efafa/LICENSE)，Copyright (c) 2021 kitUIN。请求构造、响应校验和候选映射由 Dart 实现，没有打包上游库或站点网页。

[隐私与使用条款](https://saucenao.com/legal.html)说明搜索图片和缩略图会短期保存，并规定账号与请求限制。正式分发前需分模式核对，验证限额、隐私告知、鉴权与失败处理。当前保持待验。

0.1.2 只跳过分数有效且两组链接均为空的网页结果行。整页没有可用来源、畸形链接和非法分数仍报错。个人 API、自动选择、站点授权及请求字段未变。
