/// iOS 移植里自行补上的中文界面文案。英文模式下由 tr() 查这张表。
enum AppEnglish {
    static let en: [String: String] = load()
    private static func load() -> [String: String] {
        var d: [String: String] = [:]
        for line in raw.split(separator: "\n") { let p = line.components(separatedBy: "\t"); if p.count == 2 { d[p[0].replacingOccurrences(of: "⏎", with: "\n")] = p[1].replacingOccurrences(of: "⏎", with: "\n") } }
        return d
    }
    private static let raw = #"""
    没有找到可用的后置相机	No rear camera is available
    相机启动失败，请重开 App 再试	The camera failed to start. Reopen the app and try again
    拍摄没有成功：{0}	Capture failed: {0}
    上一张还没拍完	The previous photo is still being processed
    相机还没准备好	The camera is not ready yet
    RAW 合成不支持变焦，请先回到镜头原始焦段	RAW stacking does not support zoom. Return to the lens's native focal length first
    这颗镜头不提供 RAW 数据	This lens does not provide RAW data
    没有收到图像	No image was received
    RAW 只能在这颗镜头的原始焦段拍摄，已切回去	RAW can only be shot at this lens's native focal length. Switched back
    这颗镜头不支持实况照片	This lens does not support Live Photos
    这个 LUT 文件已损坏，请删除后重新导入	This LUT file is damaged. Delete it and import it again
    已导入 {0} 个 LUT	Imported {0} LUTs
    这个焦段不能出 RAW，已改回 LUNA. HQ	This focal length cannot capture RAW. Switched back to LUNA. HQ
    相框照片已保存	Framed photo saved
    文件超过 25 MB	The file is larger than 25 MB
    一次最多导入 {0} 个，其余已跳过	You can import at most {0} at a time. The rest were skipped
    照片编码失败	Photo encoding failed
    无法开始写入	Could not start writing
    写入中断	Writing was interrupted
    写入失败	Writing failed
    视频处理失败	Video processing failed
    没有保存照片的权限。请到“设置 › Hassle Kam › 照片”里允许添加照片	No permission to save photos. Allow adding photos in Settings › Hassle Kam › Photos
    保存失败：{0}	Save failed: {0}
    尚未设置社群链接（App/AppLinks.json）	Community links are not set (App/AppLinks.json)
    关注开发者	Follow the developer
    新版本 {0}	New version {0}
    稍后	Later
    跳过此版本	Skip this version
    前往下载	Download
    快门	Shutter
    光圈模拟	Aperture simulation
    最近的照片	Latest photo
    LUNA 引擎	LUNA engine
    经典 4:3 与 16:9 画幅 — 层次丰富，质感细腻	Classic 4:3 and 16:9 frames — rich layers and fine texture
    平衡强光区域，完整保留暗部细节	Balances harsh highlights and keeps shadow detail
    普通照片	Standard
    点按或拖动图片进行对比	Tap or drag the photo to compare
    新图标会在你离开应用时自动更新 · 之后可在设置中更改。	The new icon updates after you leave the app. You can change it later in Settings.
    打开系统设置	Open Settings
    打开设置时相机会暂停，以节省电量	The camera pauses while Settings is open to save battery
    LUNA.4I - LUNA AI 图像处理算法	LUNA.4I - LUNA AI image processing
    自定义普通照片算法、LUNA AI HDR，并查看图像处理方式	Customize the normal photo algorithm and LUNA AI HDR, and see how images are processed
    更新内容	What's New
    查看 {0} 版的更新内容	See what's new in version {0}
    检查更新	Check for Updates
    从 GitHub 检查最新版本	Check GitHub for the latest version
    已是最新版本	You already have the latest version
    未设置更新源（AppLinks.json）	Update source is not set (AppLinks.json)
    检查失败，请稍后再试	Check failed. Try again later
    加入群组	Join the group
    官方社区	Official community
    拍摄与保存	Capture & Save
    额外保存 RAW（DNG）文件	Also save RAW (DNG) files
    仅当镜头支持 RAW 时可用，会额外占用空间。	Available only when the lens supports RAW. Uses extra storage.
    UP：由手机处理图像	UP: let the phone process the image
    仅在 UP 模式下生效。开启：合成手机已降噪 / 锐化过的帧（合成后再锐化更轻）。关闭：合成原始帧，由 App 自行处理。	Only applies in UP mode. On: merge frames the phone has already denoised and sharpened, then sharpen more lightly. Off: merge the original frames and let the app process them.
    弱光：由手机处理（系统夜景模式）	Low light: let the phone process it (system Night mode)
    开启：用手机自带的夜景 / AI 模式拍摄弱光照片（色彩和纯净度接近系统相机），前提是手机厂商允许第三方 App 调用；只输出 1 张，跳过 LUNA 合成。手机不支持时自动改用 LUNA Night。	On: shoot low-light photos with the phone's Night / AI mode, if the maker allows third-party apps to use it. Outputs one photo and skips LUNA stacking. Falls back to LUNA Night when unsupported.
    HQ 照片上的 LUNA 标志	LUNA mark on HQ photos
    在高质量照片左上角印上 LUNA 字样，无论用哪种边框都留在画面内。	Print LUNA in the top-left of high-quality photos. It stays inside the frame whichever border you use.
    保留全画幅原图	Keep the full-frame original
    额外保存一份未裁切 65:24、未套滤镜的版本。	Also save a copy that is not cropped to 65:24 and has no filter.
    拍摄后自动保存	Save automatically after capture
    选择一种样式，点图片即可切换	Choose a style. Tap a preview to switch
    无边框照片	Photo without frame
    仅保存裁切为 65:24 的干净照片，无文字。	Save only the clean 65:24 crop, with no text.
    带相框照片	Framed photo
    白边 + 机型参数水印。	White border plus camera and exposure text.
    操控与音效	Controls & Sound
    音量键快门	Volume-key shutter
    音量加/减键可当实体快门用。	Use the volume up/down keys as a shutter.
    经典快门帘音	Classic shutter sound
    拍摄时发出“咔嚓”声。	Play a shutter click when taking a photo.
    对焦完成时的“嘀嗒”声	Focus confirmation tick
    像胶片机一样的对焦锁定声。	A focus-lock tick like a film camera.
    跟随手机静音模式	Follow the phone's silent mode
    手机处于静音或振动模式时关闭所有音效。	Mute all sounds when the phone is silent or vibrating.
    构图网格	Composition grid
    九宫格辅助线，打开后显示在取景框上。	Rule-of-thirds guides on the viewfinder.
    相框	Frame
    相框上的机型名	Camera name on the frame
    显示在带边框照片的参数行。留空则使用默认名称。	Shown on the framed photo's info line. Leave empty to use the default name.
    手柄拨轮：手动对焦	Grip dial: manual focus
    仅 4:3 界面可用（XPAN 按钮菜单 ▸ 4:3）。开启：左右滑动拨轮手动对焦（滑到最左回到自动对焦）。关闭：滑动拨轮调节 EV（右滑更亮）。	Only on the 4:3 interface (XPAN menu ▸ 4:3). On: slide the dial to focus manually; slide fully left to return to autofocus. Off: slide the dial to change EV; slide right to brighten.
    机身颜色：苔绿	Body color: moss green
    X2D II 界面的苔绿配色（机身、屏幕模块、按键、焦距按钮、手柄）。关闭：默认的黑灰色。关闭设置后生效。	Moss-green colors for the X2D II body, screen, keys, focal-length buttons, and grip. Off: the default dark gray. Takes effect after Settings closes.
    重启 X2D	Restart X2D
    重置 X2D II 电源键与启动动画，方便重新预览测试。	Reset the X2D II power key and boot animation so you can preview them again.
    转场效果	Transition
    切换镜头（广角 / 1× / 长焦）时的转场样式。	Transition style when switching lenses (ultra-wide / 1× / telephoto).
    变焦模糊	Zoom blur
    关闭快门帘	Shutter curtain
    LUNA. FRAME AI 密钥（可选）	LUNA. FRAME AI key (optional)
    留空则完全使用本地离线 AI；填写 Gemini API Key 可额外启用云端语义分析。	Leave empty to use only on-device AI. A Gemini API key can also enable cloud analysis.
    已填写密钥 · 本地离线分析仍会同时使用	Key saved · on-device analysis still runs as well
    设备	Device
    镜头信息	Lens info
    点按可查看手机各后置摄像头的参数。	Tap to see the parameters of each rear camera.
    裁切	crop
    重看启动动画	Replay startup animation
    重播 Yume. 欢迎动画并选择模式	Replay the Yume. welcome animation and choose a mode
    Hassle Kam iOS {0} · 对应原版 {1}⏎算法、神经网络与参数来自 Yume. System / Đỗ Đạt 的 XPAN-MODE 项目，仅供个人学习使用。	Hassle Kam iOS {0} · based on original {1}⏎Algorithms, neural networks, and parameters come from the XPAN-MODE project by Yume. System / Đỗ Đạt, for personal study only.
    设置	Settings
    完成	Done
    LUNA. FRAME · Gemini API 密钥	LUNA. FRAME · Gemini API key
    保存	Save
    清除	Clear
    取消	Cancel
    应用图标	App Icon
    选择主屏幕图标（离开应用后自动更新）	Choose the Home Screen icon. It updates after you leave the app
    iOS 没有 Camera2 Extensions；“自动”与“Extensions”改走 LUNA.4I：有 RAW 用 RAW 1×，否则多帧合成。处理完成后才保存。	iOS has no Camera2 Extensions. Auto and Extensions use LUNA.4I: RAW 1× when RAW is available, otherwise multi-frame stacking. The photo is saved after processing.
    大幅压低高光，保留电脑屏幕上的文字、灯泡细节，以及自然的冷白 / 暖黄光色。	Strongly holds highlights, keeping text on screens, bulb detail, and natural cool-white or warm-yellow light.
    默认	Default
    圣诞帽	Santa hat
    落雪	Falling snow
    松枝	Pine
    暖灯	Warm lights
    北欧红	Nordic red
    雪花	Snowflake
    围巾	Scarf
    驯鹿	Reindeer
    冰霜	Frost
    月桂	Laurel
    随时可以在设置中重新更换。	You can change it again anytime in Settings.
    拨盘：曝光补偿	Dial: exposure compensation
    拨盘：手动对焦	Dial: manual focus
    新	NEW
    长按以启动	Hold to start
    你好，摄影师	Hello, photographer
    选择滤镜	Choose filter
    滤镜	Filter
    语言	Language
    简体中文	Simplified Chinese
    """#
}
