# Danbooru 1.5.6 · 源码来源

1.5.6 浏览与搜索在计数标签不超过两个时省去资料请求，复杂表达式仍由站点解释。按[上游账号规则](https://github.com/danbooru/danbooru/blob/fac7a346c318ce07dd4bcc3bced71aa2014bd049/app/models/user.rb#L788-L796)核对最低查询上限。多标签查询优先使用账号明确返回的上限，未返回时由服务端判定。已配置密钥的请求仍要求完整身份。域名、权限、内容过滤、请求间隔和分页方式不变。未引入上游代码。

1.5.5 图池分页和标签关系按集合判重，保留游标中的原始 ID 顺序和重复项，翻页仍按接口原始行数判断。未改变权限、域名或登录方式。

1.5.4 保留社交写入核验、分页、详情关系和作者识别，删除被前序分派覆盖的旧分支。权限和域名不变。

此 Dart 适配器与通用宿主桥配合提供浏览、标签、评论、收藏、投票及下载。共用 adapter 模块带有旧站点名称和凭据字段定义。字段值在执行时由当前实例提供，源码不包含服务账号。

- 对照 [Boorusama 5972548 的许可标识](https://github.com/khoadng/Boorusama/blob/5972548ecd6e32622b8476776490251d61d6a099/README.md)、[评论编辑行为](https://github.com/khoadng/Boorusama/blob/5972548ecd6e32622b8476776490251d61d6a099/lib/boorus/danbooru/comments/editor/src/pages/comment_create_page.dart) 和 [黑名单状态处理](https://github.com/khoadng/Boorusama/blob/5972548ecd6e32622b8476776490251d61d6a099/lib/boorus/danbooru/blacklist/src/providers/blacklisted_tags_notifier.dart)。上游标识 GPLv3，本实现参考行为，没有引入其 Flutter 页面、状态组件或资源。
- 对照 [Danbooru b819df6 的收藏回调](https://github.com/danbooru/danbooru/blob/b819df6635e6eb21bce131148019dbd174880f52/app/models/favorite.rb) 和 [投票接口](https://github.com/danbooru/danbooru/blob/b819df6635e6eb21bce131148019dbd174880f52/app/controllers/post_votes_controller.rb)。上游服务代码采用 [BSD 两条款许可](https://github.com/danbooru/danbooru/blob/b819df6635e6eb21bce131148019dbd174880f52/LICENSE)。包内未引入 Ruby 实现、作品或真实账号数据。

源码范围不授予使用服务或复制作品的权利。上游[服务条款模板](https://github.com/danbooru/danbooru/blob/84bc9a26f99179b0793d8a860bba5fe714104185/app/views/static/terms_of_service.html.erb#L25-L28)限制未满 18 岁使用服务。[API 说明](https://safebooru.donmai.us/wiki_pages/help:api)区分读取与写入限额。正式分发另行核对适用条款、用户资格、权限、限速、内容处理及账号操作回读。
