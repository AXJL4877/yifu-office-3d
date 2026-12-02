# 意符文化办公室 · 3D 协作空间

中海中心 18F 办公室的三维白模与多人实时布局协作页面，浏览器打开即可旋转、缩放、查看与多人协作编辑。

在线查看：https://axjl4877.github.io/yifu-office-3d/

- `index.html`：three.js 查看器与多媒体画板 / 碰撞防穿模 / 多人实时协作前端
- `office.glb` / `office-glb.txt`：模型文件（由 Blender 导出）
- `env/`：窗外实景全景（[Poly Haven](https://polyhaven.com/hdris) CC0）：每套 1K `.hdr` 用于光照与玻璃反射，6K / 4K `.jpg` 作窗外背景；可在「显示 → 窗外实景」切换，或上传自己的 2:1 全景图（只存本机）
- `cloud-config.js`：云端多人协作配置（填好后全员生效）
- `supabase-setup.sql`：Supabase 数据库、口令校验 RPC 与画板媒体存储桶一键初始化 SQL

## 开启跨设备多人实时协作（Supabase 免费版，3 步完成）

1. 登录 [supabase.com](https://supabase.com) 新建一个免费项目（区域选 **Singapore** 或 **Tokyo**）。
2. 在 Supabase 左侧打开 **SQL Editor → New query**，复制粘贴 [supabase-setup.sql](supabase-setup.sql) 全部内容并点击 **Run**（可在第 14 行把默认编辑口令 `yifu2026` 改成你们团队自己的口令）。
3. 在 Supabase **Project Settings → API** 复制 `Project URL` 和 `anon public` key，填入本目录的 [cloud-config.js](cloud-config.js) 并推送到 GitHub 即可全员生效。
