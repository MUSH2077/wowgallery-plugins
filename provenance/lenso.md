# Lenso 0.1.2 · 源码来源

0.1.2 在发送请求前拒绝包含空白或控制字符的个人密钥，不改写用户输入。首次提交与用户确认的翻页提交使用同一检查。域名、权限与请求格式保持不变。

以个人密钥提交普通图片搜索。允许 duplicates、landmarks、similar 和 related，翻页会再次提交图片。

参考了[开发者文档](https://github.com/lenso-ai/reverse-image-search-api/blob/71836e0a05cd4caaba8996e85cd5b2dd012c64b0/README.md) 和 [服务入口](https://api.lenso.ai/en/page/api)。固定仓库根目录未取得 LICENSE，不推定示例、图标或截图可再分发。仅参考公开字段，独立实现 Dart 参数检查、分页和错误处理。

没有实现人脸搜索。普通图片仍可能含个人信息，分发前需核对输入授权、套餐、保留政策及重投提示。当前为待验证服务。

源码许可与服务使用范围分别适用。参见 [NOTICE](../NOTICE)。
