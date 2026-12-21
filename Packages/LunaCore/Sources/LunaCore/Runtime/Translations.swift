/// 参考项目自带的中文文案（I18nPacks.kt 的 packZh）。
enum Translations {
    static let zh: [String: String] = load()
    private static func load() -> [String: String] {
        var d: [String: String] = [:]
        for line in raw.split(separator: "\n") { let p = line.components(separatedBy: "\t"); if p.count == 2 { d[p[0].replacingOccurrences(of: "⏎", with: "\n")] = p[1].replacingOccurrences(of: "⏎", with: "\n") } }
        return d
    }
    private static let raw = #"""
    Thuật toán xử lý hình ảnh LUNA. 4I - LUNA AI	LUNA. 4I - LUNA AI 图像处理算法
    Tùy chỉnh thuật toán ảnh thường, LUNA AI HDR và xem cách xử lý ảnh	自定义普通照片算法、LUNA AI HDR 并了解图像处理原理
    Thuật toán LUNA AI HDR	LUNA AI HDR 算法
    Tùy chọn phân tích HDR	HDR 分析选项
    Tiêu chuẩn	标准
    Nhẹ	轻柔
    Mạnh	强力
    Nâng cao	高级
    Khử cháy sáng mạnh tay, cân bằng hài hòa vùng sáng gắt với môi trường xung quanh và giữ độ tương phản sâu.	强力高光压制，自然平衡刺眼光源与周围环境，同时保留深邃对比度。
    Ghép đa phơi sáng đa tầng V1: giữ rõ từng chi tiết vùng sáng gắt và mở sáng vùng tối mượt mà, không viền đen.	V1 多尺度多曝光融合：清晰保留强光区每一处细节，平滑提亮暗部且无黑边光晕。
    Khử cháy sáng mạnh tay hơn, cân bằng hài hòa vùng sáng gắt với môi trường xung quanh theo mắt nhìn.	更强的高光压制，使刺眼亮部与周围环境自然协调，更贴近人眼观感。
    Xử lý HDR tiêu chuẩn cho ra những bức ảnh tương phản sáng tối tuyệt vời.	标准 HDR 处理，呈现出色的明暗光影对比度。
    Cho ra ảnh HDR chất lượng tốt với hiệu ứng ánh sáng phát sáng chân thực.	输出高质量 HDR 照片，保留真实自然的高光发光质感。
    Thuật toán HDR	HDR 算法
    Chọn lõi xử lí HDR để so sánh trực tiếp trên mọi chế độ chụp từ Thường đến 100MP.	选择 HDR 核心算法，在普通至 100MP 所有拍摄模式下直接对比。
    v3.3: viền ôm sát 1px (0% pixel vuông), khử viền tím, giấy trắng sạch không lốm đốm, căn chỉnh siêu mịn trên mọi chế độ đến 100MP.	v3.3：1px 紧贴边缘（0% 方块像素）、去紫边、白纸纯净无斑点、亚像素对齐，支持至 100MP。
    Classic (v2.0): thuật toán tuyến tính đơn điệu cổ điển từ bản tham chiếu, nén sáng tự nhiên cho mọi chế độ từ Thường đến 100MP.	Classic (v2.0)：经典参考版纯线性单调 HDR，普通至 100MP 全模式自然高光过渡。
    v3.3 (Mới)	v3.3（新）
    Classic (v2.0)	Classic (v2.0)
    Nhấn: f/1.48–f/4 · Giữ: X2D II ↔ XPAN	短按：f/1.48–f/4 · 长按：X2D II ↔ XPAN
    Nhấn giảm âm	短按音量减键
    Chụp ảnh	拍照
    Nhấn 1 lần để chụp ảnh	按一次即可拍照
    Phân tích bố cục & màu AI	AI 智能构图与色彩指引
    Xoay vòng 4 nấc f/1.48 – f/4	循环切换 f/1.48 – f/4 四档
    Nút AI	AI 按键
    Thao tác nhanh	快捷操作
    1. Nhấn	单击
    2. Nhấn	双击
    Đổi lá khẩu	切换光圈叶片
    Giảm âm lượng	音量减键
    Bấm giảm âm lượng để bật LUNA.FR	按音量减键开启 LUNA.FR
    Người & Chân dung	人物与人像
    Tòa nhà & Kiến trúc	建筑与高楼
    Chùa & Tháp cổ	寺庙与古塔
    Cây cối & Tán lá	树木与枝叶
    Phong cảnh & Bầu trời	风景与天空
    Đường phố & Hành lang	街景与长廊
    Vật tĩnh & Đồ vật	静物与器物
    Đồ ăn & Cà phê	美食与咖啡
    Hoa & Cận cảnh	花卉与微距
    Thú cưng & Động vật	宠物与动物
    Tối giản & Sáng tối	极简与光影
    Giữ máy song song mặt bàn (góc flat-lay), lấy nét vào món chính	保持手机平行桌面（俯拍），对焦主菜
    Chụp góc nghiêng 45° để món ăn & đồ uống có chiều sâu hấp dẫn	采用45°斜角拍摄，让美食与饮品更有层次感
    Tiến gần hoặc dùng tele để xóa phông làm nổi bật cánh hoa	靠近拍摄或使用长焦虚化背景，突出花瓣质感
    Hạ thấp máy ngang tầm mắt thú cưng để bắt khoảnh khắc tự nhiên	降低机位至宠物视线高度，抓拍自然瞬间
    Hạ thấp góc máy hướng lên mái chùa/tháp, giữ trục đối xứng uy nghi	降低机位仰拍寺庙/古塔飞檐，保持庄严对称
    Hạ thấp máy, hướng lên nhẹ để tòa nhà vươn cao sắc nét	放低机位微仰拍，让建筑线条挺拔锐利
    Giữ chắc tay & hạ nhẹ EV để đèn đêm rực nét không bị cháy sáng	握稳手机并微降曝光，让夜景灯光绚丽不过曝
    Đặt chùa/tháp tại điểm 1/3, giữ trọn dáng mái cong & khoảng trời	将寺庙/古塔置于三分点，保留飞檐轮廓与天空留白
    Đặt tòa nhà tại điểm 1/3, giữ thẳng trục đứng kiến trúc	将建筑置于三分点，保持竖直线条笔直
    Bố cục ẩm thực gọn sạch, đặt món chính nổi bật ở điểm 1/3	干净美食构图，将主菜突出放在三分点
    Đặt bông hoa tại điểm 1/3, hậu cảnh dịu mắt làm nổi bật cánh hoa	将花朵置于三分点，柔和背景衬托花瓣
    Đặt thú cưng tại điểm 1/3, chừa khoảng trống theo hướng nhìn	将宠物置于三分点，沿视线方向留出空间
    Lùi ra xa 1–2 bước để lấy trọn dáng & không gian	后退1–2步，保留完整身姿与空间感
    Hạ máy ngang tầm mắt để góc chụp tự nhiên hơn	降低机位至平视高度，视角更自然亲切
    Nâng góc máy lên nhẹ 10–15° cho gương mặt thanh thoát	机位略微抬高10–15°，让面部线条更柔和
    Tiến lại gần 1–2 bước để chủ thể nổi bật hơn	走近1–2步，让主体更加突出
    Nâng nhẹ góc máy hoặc đổi hướng né hậu cảnh rối	微抬机位或微调角度，避开杂乱背景
    Giữ ngang tầm mắt, chừa khoảng thở trên đầu	保持平视，头顶留出适度呼吸空间
    Lùi ra xa 1–2 bước để mở rộng bố cục	后退1–2步以扩展画面构图
    Tiến lại gần 2–3 bước để chủ thể rõ nét hơn	走近2–3步，主体细节更清晰锐利
    Hạ thấp máy, hướng lên nhẹ để kiến trúc vươn cao	放低机位微微仰拍，展现建筑挺拔感
    Nâng góc máy lên nhẹ để mở rộng góc nhìn	略微抬高机位以拓展画面视野
    Chân dung đặt điểm 1/3, chừa khoảng thở trên đầu	三分法构图人像，头顶留白更自然
    Xóa phông nhẹ bằng tele, tách chủ thể khỏi nền rối	中长焦柔化背景，将人物从杂乱环境中抽离
    Lồng tiền cảnh mờ nhẹ, tạo chiều sâu chân dung	柔化前景衬托，增强人像立体层次感
    Chân dung cân đối giữa khung, tập trung biểu cảm	居中平衡构图，聚焦自然神态与表情
    Bắt trọn khoảnh khắc tự nhiên ở góc khung hình	捕捉画面边角的自然生动瞬间
    Chừa khoảng thở hướng nhìn, làm nổi bật chủ thể	在视线方向留白，突出主体呼吸感
    Tận dụng đường dẫn hướng ánh nhìn về chủ thể	利用引导线将视线自然聚焦至主体
    Lùi ra xa hoặc mở rộng khung, tránh cắt đầu & tay chân	后退或放宽画幅，避免裁切头顶或肢体
    Biểu tượng ứng dụng	应用图标
    Quay lại	返回
    Áp dụng	应用
    Đã đổi biểu tượng ứng dụng	应用图标已更新
    Vuốt ngang để chọn biểu tượng ứng dụng yêu thích cho mùa Giáng sinh.	左右滑动选择你喜欢的圣诞版应用图标。
    Có thể thay đổi lại bất cứ lúc nào trong phần Cài đặt.	随时可以在设置中重新更改。
    Ứng dụng sẽ tự thoát sau khi đổi logo · Có thể thay đổi lại trong phần Cài đặt.	更改图标后应用将自动退出 · 随时可在设置中重新更改。
    Đổi biểu tượng & Bắt đầu ›	更换图标并开始 ›
    Chọn biểu tượng màn hình chính (ứng dụng sẽ tự thoát để cập nhật)	选择主屏幕图标（应用将自动退出以完成更新）
    Mặc định	默认
    Mũ Noel	圣诞帽
    Tuyết phủ	落雪
    LUNA. HDR: Bật	LUNA. HDR: 开启
    LUNA. HDR: Tự động	LUNA. HDR: 自动
    LUNA. HDR: Tắt	LUNA. HDR: 关闭
    AI HDR đa phơi sáng thế hệ mới	新一代多曝光 AI HDR
    Luôn tích hợp sẵn trên mọi chế độ chụp: tự phân tích ánh sáng và ghép đa phơi sáng theo dải, giữ rõ chi tiết bóng đèn/nguồn sáng gắt và chữ viết trên nền trắng, đồng thời giữ vùng tối thoáng sáng tự nhiên.	全模式默认集成：自动分析光线并分带融合多帧曝光，保留强光灯泡细节与白底清晰文字，同时让暗部通透自然。
    AI HDR (LUNA.4I)	AI HDR (LUNA.4I)
    Luôn bật ghép đa phơi sáng AI HDR làm lõi xử lí trên mọi chế độ chụp: cứu chi tiết bóng đèn gắt, giữ chữ rõ nét trên nền trắng và vùng tối thoáng sáng tự nhiên.	在所有拍摄模式中保持多曝光 AI HDR 作为核心处理：压住强光灯泡不过曝、白底文字清晰、暗部通透自然。
    LUNA.4I AI HDR tích hợp mọi chế độ	全模式集成 LUNA.4I AI HDR
    Ghép đa phơi sáng AI HDR luôn hoạt động trên cả XPAN & X2D II: giữ rõ bóng đèn gắt và nét chữ trên nền trắng, giảm tối bóng lan xung quanh cho ảnh sáng trong tự nhiên.	XPAN 与 X2D II 全模式常驻多曝光 AI HDR：清晰保留灯泡与白底文字，减少周围暗部溢出，画面更通透自然。
    Nhánh thông	松枝
    Đèn vàng	暖灯
    Đỏ Bắc Âu	北欧红
    Bông tuyết	金雪花
    Khăn len	围巾
    Tuần lộc	驯鹿
    Sương giá	冰霜
    Nguyệt quế	金花环
    Độ phân giải cao 100MP nội suy trở lại	100MP 插值高像素模式回归
    Khôi phục chế độ chụp độ phân giải cao 100MP nội suy trên X2D II khung 4:3, giữ trọn chi tiết sắc nét khi phóng lớn.	X2D II 4:3 画幅重新支持 100MP 插值高分辨率拍摄，放大裁切依然清晰锐利。
    Đáng chú ý	亮点功能
    Hai điểm nhấn cốt lõi mới trên phiên bản 8.0 — xem trực tiếp cách hoạt động bên dưới.	8.0 版本两大核心升级 — 介绍视频即将上线。
    Xem lại	重播
    Trợ lý bố cục AI thời gian thực — nhận diện chủ thể, gợi ý góc chụp và cân bằng khung hình tự động.	实时 AI 构图助手 — 智能识别主体、推荐拍摄角度并自动平衡画面。
    Giả lập lá khẩu	光圈星芒模拟
    Hiệu ứng tia sao quang học 6–12 cánh theo khẩu độ f/1.8 – f/4, theo dõi mượt 60 FPS từ khung ngắm đến ảnh xuất.	模拟 f/1.8 – f/4 光圈 6–12 针光学星芒，从取景器到成片全程 60 FPS 顺滑追踪。
    Video giới thiệu · Sắp cập nhật	介绍视频 · 即将更新
    Tỉ lệ 16:9	16:9 画幅
    100MP nội suy	1亿像素插值
    Đang bật · 100MP nội suy	已开启 · 1亿像素插值
    Đang bật · Khung 16:9	开启 · 16:9 电影画幅
    Tắt · Khung 4:3 mặc định	关闭 · 默认 4:3 画幅
    Đang mở rộng góc để đọc thêm chi tiết...	正在切换广角以读取更多画面细节...
    Đang lùi về 1× để đọc thêm chi tiết...	正在退回 1× 以读取更多画面细节...
    Bắt trọn điểm nhấn nổi bật ở góc khung hình	锁定画面角落的突出主体
    Bố cục hiện tại đã chuẩn	当前构图已很标准
    Bố cục hiện tại đã chuẩn, có thể bấm chụp ngay	当前构图已很标准，可直接拍摄
    Chụp ảnh, tôi muốn chụp ảnh dọc	拍摄，我想拍竖图
    Chụp ảnh, tôi muốn chụp ảnh ngang	拍摄，我想拍横图
    Góc chéo năng động, dẫn mắt theo đường nét	动感对角线构图，线条引导视线
    Hạ nhẹ EV -0.7 để giữ khối sáng tối & bóng ngược sáng	降低曝光 -0.7 EV，保留明暗层次与剪影质感
    Đóng khung cột đôi hai bên, đặt chủ thể nổi bật ở giữa	立柱框架构图，主体居中更显立体突出
    Đóng khung mái hiên & tán lá, tạo chiều sâu đậm chất nghệ thuật	飞檐与枝叶框架构图，营造中式意境纵深
    Đóng khung tự nhiên (Frame-in-Frame), gom ánh nhìn vào chủ thể	自然框架构图，聚拢视线突出主体
    Bố cục đường chéo giao cắt (X/V), tạo nhịp hình học sắc nét	交叉对角线构图（X/V），几何张力鲜明
    Bố cục đường chéo năng động, chia mảng sáng tối có lực hút	动感对角线构图，明暗分割更具张力
    Đường dẫn hội tụ từ tiền cảnh, hút ánh nhìn thẳng vào chủ thể	前景引导线汇聚，将视线直引主体
    Bố cục tam giác vững chãi, tôn dáng chủ thể ở đỉnh trung tâm	稳固三角构图，凸显中心顶点主体
    Tương phản sáng tối rõ khối, nhấn bóng ngược sáng đầy cảm xúc	明暗剪影强对比，光影氛围富有故事感
    Đa lớp tiền-trung-hậu cảnh, hòa sắc ấm lạnh tạo chiều sâu	多层次纵深与冷暖色彩呼应，画面更耐看
    Tĩnh vật & Đồ vật	静物与物体
    Giữ máy song song mặt phẳng (góc chụp từ trên xuống)	保持手机与桌面平行（俯拍构图）
    Thu gọn góc hoặc dọn bớt chi tiết thừa quanh vật thể	收紧构图或清理物体周围杂物
    Lấy nét chuẩn vào vật thể, giữ góc máy ổn định	对准主体合焦，保持机身平稳
    Đặt vật thể tại điểm 1/3, bố cục tĩnh vật gọn sạch	物体置于三分点，静物构图简洁干净
    Cận cảnh tách vật thể, loại bỏ chi tiết thừa xung quanh	近景突出物体细节，避开周围杂乱元素
    Tĩnh vật cân đối giữa khung, làm nổi bật hình khối & chi tiết	静物居中构图，凸显质感与立体轮廓
    Góc chụp tối giản, chừa khoảng trống làm nổi bật vật thể	极简留白视角，让主体物体更突出
    Khoảng trống tối giản, làm nổi bật chủ thể	极简留白构图，突出主体
    Khung trắng đầy đặn hòa đỏ góc dưới trái & xanh lá góc trên phải, tên máy cơ học.	纯白全边框融合左下红晕与右上绿晕，机械感机型字体。
    Mở rộng khung hình để lấy trọn chủ thể	拉远画面以完整收入主体
    Noel Khung Sắc Màu	圣诞彩晕画框
    Đã ở góc rộng nhất, hãy lùi nhẹ 1 bước	已是最大广角，请轻退一步
    LUNA. 4I Bố cục & Góc chụp đa hướng	LUNA. 4I 多方向构图与视角引导
    Phiên bản Giáng Sinh 8.0 Noel Edition	8.0 圣诞特别版 Noel Edition
    Màn khởi động Noel mới kèm logo Yume. phát sáng đỏ, tuyết rơi tương tác nghiêng máy và 5 khung ảnh Giáng Sinh.	全新圣诞启动动画配红光 Yume. 标志、重力感应互动飘雪与 5 款节日相框。
    Chùm tia khẩu quang học 60 FPS	60 FPS 光学光圈星芒
    4 nấc khẩu f/1.48–f/4 trên X2D II & XPAN, pop-up cam đàn hồi, AI PeakLightNet v3.3 chống nhấp nháy và PSF nhiễu xạ tự nhiên.	X2D II 与 XPAN 支持 f/1.48–f/4 四档光圈、弹性橙色弹窗、PeakLightNet v3.3 防闪烁 AI 与自然衍射 PSF。
    LUNA.FR Bố cục & Gợi ý màu AI	LUNA.FR 构图引导与 AI 色彩建议
    Nhận diện cảnh ngang/dọc, hướng dẫn xoay góc chụp, gợi ý màu Vivo Zeiss trong trẻo cho chân dung và nút tích ✓ xác nhận.	识别横竖构图、引导旋转机位、人像优先推荐清透 Vivo Zeiss 色彩并新增 ✓ 确认切换按钮。
    LUNA Zoom SR & Khử nhiễu vùng tối AI	LUNA 变焦超分与暗部 AI 降噪
    Siêu phân giải khử vỡ hạt offline khi zoom số ≥ 1.45× và khử nhiễu chọn lọc chỉ trên vùng tối, giữ nguyên chi tiết vùng sáng.	数码变焦 ≥ 1.45× 自动启用离线神经超分，配合暗部选择性 AI 降噪，完整保留高光细节。
    X2D II khung 16:9 & Thân máy Xanh rêu	X2D II 16:9 画幅与苔藓绿机身
    Thêm tỷ lệ điện ảnh 16:9, bảng màu thân máy Xanh rêu, nút nguồn phát sóng tín hiệu và căn chuẩn tâm logo khởi động.	新增电影感 16:9 画幅、苔藓绿机身配色、X2D II 电源信号波纹与精准居中的启动标志。
    Thước thủy bình phần cứng siêu ổn định	超稳定硬件电子水平仪
    Khôi phục thước cân bằng XPAN, chuyển sang gia tốc kế phần cứng kèm tự phục hồi cảm biến, không còn bị đứng ở XPAN & X2D II.	恢复 XPAN 水平仪，切换至硬件加速度计并加入传感器自动恢复监测，彻底解决 XPAN 与 X2D II 卡死问题。
    Tối ưu chuyên sâu Camera2 OPPO & Samsung	OPPO 与三星 Camera2 深度适配
    Hồ sơ OemCameraProfile riêng lọc ID khóa, chống treo khi mở phiên & chụp trên ColorOS/OneUI, giữ nguyên luồng gốc Xiaomi/Vivo.	独立 OemCameraProfile 过滤受限系统 ID，彻底修复 ColorOS/OneUI 无法开镜与拍照卡死，同时保持小米/vivo 原生流程不变。
    Cộng đồng & Trải nghiệm hoàn thiện	社区入口与细节体验完善
    Tích hợp mục Cộng đồng trong Cài đặt, làm mới Tour tính năng & Có gì mới phong cách Yume. cùng trọn bộ 12 ngôn ngữ.	设置中新增社区入口，全面翻新 Yume. 风格功能导览与更新日志，并完善 12 种语言本地化。
    Nhận diện cảnh ngang/dọc trên X2D II, hướng dẫn xoay góc chụp và luôn hiển thị sẵn nút kích hoạt.	在 X2D II 上自动识别横竖拍场景、引导旋转角度，并默认常驻显示触发按钮。
    Gợi ý màu AI chủ động & tối ưu chân dung	AI 色彩手动确认与人像优化
    Ưu tiên màu Vivo Zeiss trong trẻo cho chân dung, hạn chế Leica M9 và thêm nút tích ✓ xác nhận đổi màu.	人像优先清透的 Vivo Zeiss 色彩，降低 Leica M9 触发率，并新增 ✓ 按钮手动确认换色。
    Logo khởi động Yume. phát sáng đỏ	Yume. 红色辉光启动徽标
    Làm mới chữ viết tay Yume. đồng bộ phong cách Luna cùng hiệu ứng ánh sáng đỏ lan tỏa mượt mà.	全新手写体 Yume. 同步 Luna 风格，搭配柔和弥散的红色光晕动效。
    Nút nguồn X2D II phát sóng & căn tâm khởi động	X2D II 电源信号波与开机居中校准
    Thêm hiệu ứng sóng tín hiệu quanh nút nguồn X2D II và căn chuẩn tâm hoạt ảnh logo H & HASSELBLAD.	为 X2D II 电源键加入脉冲光波提示，并精准居中校准 H 与 HASSELBLAD 开机动效。
    Thước thủy lực XPAN & bố cục gọn gàng	XPAN 水平仪恢复与界面精简
    Khôi phục thước cân bằng trực tiếp trên XPAN, dời nút LUNA. 4I X2D II và bỏ thanh đếm ngược thừa.	恢复 XPAN 实时水平仪，调整 X2D II 的 LUNA. 4I 按钮位置并移除多余倒计时条。
    Tối ưu hiệu năng & ổn định hệ thống	性能优化与系统稳定性提升
    Cải thiện độ mượt kính ngắm, tốc độ phản hồi cảm biến và độ ổn định khi chuyển đổi thân máy.	提升取景器流畅度、传感器响应速度以及切换机身模式时的稳定性。
    Kiểm tra cập nhật	检查更新
    Kiểm tra bản phát hành mới nhất từ GitHub	从 GitHub 检查最新版本
    Đang kiểm tra cập nhật…	正在检查更新…
    Có bản cập nhật mới	发现新版本
    Cập nhật ngay	立即更新
    Để sau	稍后
    Bạn đang dùng phiên bản mới nhất	当前已是最新版本
    Không thể kiểm tra cập nhật lúc này	暂时无法检查更新
    Đã có bản phát hành mới trên GitHub.	GitHub 上已有新版本发布。
    Panorama XPAN	XPAN 全景
    Full cảm biến 65:24	全传感器 65:24
    Panorama XPAN chỉ khả dụng ở chế độ XPAN	XPAN 全景仅在 XPAN 模式下可用
    Panorama XPAN bật · full cảm biến 65:24 (thử nghiệm)	已开启 XPAN 全景 · 全传感器 65:24（实验性）
    Đã tắt Panorama XPAN	已关闭 XPAN 全景
    Nhấn chụp rồi lia sang trái hoặc phải	按下快门后向左或向右平稳移动
    Lia chậm sang trái hoặc phải	请向左或向右缓慢移动
    Giữ máy thẳng ngang	请保持机身水平
    Tiếp tục lia sang phải ({0}/{1})	继续向右平移 ({0}/{1})
    Tiếp tục lia sang trái ({0}/{1})	继续向左平移 ({0}/{1})
    Đã dừng Panorama: máy bị lệch lên/xuống quá mức	全景已停止：上下偏移过大
    Đã dừng Panorama: đổi hướng đột ngột	全景已停止：方向突然反转
    Đã hủy Panorama	已取消全景拍摄
    Đang ghép phần đã chụp	正在拼接已拍摄画面
    Đang ghép Panorama LUNA. 4I...	LUNA. 4I 正在合成超清全景...
    Đã lưu Panorama XPAN siêu điểm ảnh	已保存超像素 XPAN 全景照片
    Lỗi ghép Panorama: {0}	全景合成失败：{0}
    Bắt đầu chụp ›	开始拍摄 ›
    Dùng tay để xóa tuyết	用手指滑动清除积雪
    Thuật toán LUNA. 4I mới	全新 LUNA. 4I 算法
    Tinh chỉnh chất lượng hình ảnh và tích hợp AI xử lý màu sắc.	精细调校画质并深度融合 AI 色彩处理引擎。
    QR nhóm & Ủng hộ ZaloPay	交流群二维码与 ZaloPay 赞助
    Thêm mã QR tham gia nhóm cập nhật và ủng hộ qua ZaloPay.	新增更新交流群二维码及 ZaloPay 开发者赞助入口。
    Tích hợp bảo mật	内置安全防护
    Tăng cường lớp bảo mật tích hợp ngay trong ứng dụng.	强化应用内置安全保护机制。
    Kiểm tra ID cho mọi dòng máy	全机型镜头 ID 检测
    Tự động quét và nhận diện đầy đủ ID ống kính trên mọi thiết bị.	自动扫描并完整识别各类机型的物理镜头 ID。
    Panorama siêu điểm ảnh (Thử nghiệm)	超像素全景（实验性）
    Khai thác toàn bộ cảm biến cho ảnh Panorama độ phân giải cao.	调用全传感器画幅，拍摄超高像素宽幅全景。
    Giao diện chụp HQ X2D	X2D HQ 拍摄界面
    Thiết kế lại trải nghiệm chụp HQ đồng bộ với thân máy X2D II.	重塑与 X2D II 机身风格统一的 HQ 拍摄体验。
    Chạm để đo sáng	点按测光
    Chạm trực tiếp vào khung ngắm để đo sáng và cân bằng phơi sáng tức thì.	轻触取景框即可实时测光并平衡曝光。
    Phản hồi tức thì bằng ISP phần cứng máy, chụp liên tiếp mượt mà.	直连硬件 ISP 瞬时响应，连拍流畅无延迟。
    Animation khởi động	启动动画
    Hiệu ứng khởi động Yume. hoàn toàn mới kèm âm thanh và hướng dẫn tính năng.	全新 Yume. 启动动效，配专业音效与功能导览。
    Thêm ngôn ngữ	多语言支持
    Mở rộng hỗ trợ đa ngôn ngữ ngay từ màn khởi động và trong Cài đặt.	从启动引导到设置全面扩展多语言支持。
    Xong	完成
    Chạm bất kỳ để tiếp tục ›	点击任意位置继续 ›
    Tiếp tục ›	继续 ›
    Panorama chuẩn tuyệt tác Hasselblad	哈苏大师级宽幅全景
    Khung hình 4:3 kinh điển — giàu chiều sâu và chất liệu	经典 4:3 中画幅比例 — 层次丰富，质感细腻
    5 chế độ chụp cho mọi tình huống	5 种拍摄模式，应对各种场景
    Chụp nhanh	极速抓拍
    Bấm là chụp tức thì, gần như không độ trễ để bắt trọn khoảnh khắc chuyển động.	零延迟瞬时快门，轻松定格高速动态瞬间。
    Chế độ thường	标准模式
    Cân bằng tốc độ và chất lượng nhờ LUNA.4I, tối ưu ánh sáng và màu sắc hằng ngày.	由 LUNA.4I 兼顾速度与画质，智能优化日常光影与色彩。
    Chế độ HQ	HQ 高画质
    Ghép đa khung thông minh giúp khử nhiễu sạch và giữ chi tiết sắc nét hơn.	智能多帧融合，纯净降噪同时保留锐利细节。
    HQ RAW	HQ RAW
    Xử lý từ dữ liệu thô cảm biến, bảo toàn dải tương phản rộng và chiều sâu màu tối đa.	直接处理传感器原始数据，保留更广动态范围与深邃色彩。
    Chế độ UP	UP 超清模式
    Tăng cường độ phân giải và chi tiết siêu mịn, rõ nét từng đường vân nhỏ.	超分辨率解析，纤毫毕现还原细微纹理。
    Xử lý hình ảnh cùng với các bộ lọc màu AI	影像算法引擎与 AI 色彩滤镜
    Đậm đà, sâu lắng, chất điện ảnh bụi bặm	深邃浓郁，充满胶片电影质感
    Màu sắc chân thực sát với mắt nhìn thực tế	自然真实，还原人眼所见色彩
    Rực rỡ hài hòa tùy biến theo môi trường	通透明快，随环境智能微调饱和度
    Trải nghiệm thêm nhiều tính năng nữa ở trong ứng dụng.	在应用中探索更多专业摄影功能。
    Chúc bạn có một trải nghiệm sử dụng tuyệt vời.	祝您拥有愉悦非凡的拍摄体验。
    Nhận cập nhật	获取更新
    Tham gia nhóm Zalo hoặc Telegram để nhận cập nhật mới nhất	加入 Zalo 或 Telegram 群组获取最新版本更新
    Ủng hộ nhà phát triển	支持开发者
    Chọn chế độ	选择模式
    Ngôn ngữ	语言
    Tự động	自动
    Lựa chọn	选择
    Chọn ngôn ngữ	选择语言
    Đóng	关闭
    Tự động: theo ngôn ngữ của máy (hỗ trợ 11 ngôn ngữ).	自动：跟随系统语言（支持 11 种语言）。
    Cài đặt	设置
    Camera tạm dừng khi mở cài đặt để tiết kiệm pin	打开设置时相机暂停以节省电量
    CHỤP & LƯU ẢNH	拍摄与保存
    ĐIỀU KHIỂN & ÂM THANH	控制与声音
    KHUNG ẢNH	照片相框
    THIẾT BỊ	设备
    HIỆU ỨNG CHUYỂN CẢNH	切换动画
    Hiệu ứng chuyển cảnh	镜头切换动画
    Đóng màn chập	快门闭合
    Thuật toán xử lí hình ảnh LUNA.4I mới	全新 LUNA.4I 图像处理引擎
    Thuật toán ảnh thường (LUNA.4I)	普通拍照引擎 (LUNA.4I)
    Lưu thêm file RAW (DNG)	同时保存 RAW (DNG)
    App xử lí ảnh thường	应用处理普通照片
    UP: máy xử lí ảnh	UP：设备处理图像
    Thiếu sáng: máy xử lí (chế độ đêm của máy)	夜景：使用设备自带夜景模式
    Logo LUNA trên ảnh HQ	HQ 照片添加 LUNA 标志
    Giữ ảnh gốc full-frame	保留全画幅原图
    Ảnh tự lưu sau khi chụp	拍摄后自动保存
    Phím âm lượng để chụp	音量键拍照
    Âm thanh màn trập cổ điển	经典快门声
    Tiếng “tách” khi lấy nét xong	对焦完成提示音
    Im lặng theo chế độ máy	跟随系统静音模式
    Tên máy trên khung ảnh	相框上的机型名称
    Bánh xe trên tay cầm: lấy nét tay	手柄拨轮：手动对焦
    Màu thân máy: xanh rêu	机身配色：苔藓绿
    Thông tin ống kính	镜头信息
    Có gì mới	更新日志
    Đã hiểu	知道了
    Giữ phím giảm âm	长按音量减键
    Giữ phím tăng âm	长按音量加键
    Chuyển giao diện X2D II ↔ XPAN	切换 X2D II ↔ XPAN 界面
    Tăng âm lượng	音量加
    Bộ lọc	滤镜
    Chỉnh sửa	编辑
    Đặt lại	重置
    +  Lưu thành bộ lọc	+  保存为滤镜
    MÁY ẢNH	相机
    MÀU SẮC	色彩
    Tốc độ (S)	快门 (S)
    Cân bằng trắng (WB)	白平衡 (WB)
    Lấy nét (AF / MF)	对焦 (AF / MF)
    Tương phản	对比度
    Lạnh ↔ Ấm	冷 ↔ 暖
    Lục lam ↔ Đỏ sậm	青 ↔ 品红
    Bão hoà	饱和度
    Sắc nét (áp dụng khi chụp)	锐度（拍摄时生效）
    Gốc	原图
    Tự nhiên	自然
    Chân dung	人像
    Phong cảnh	风景
    Đen trắng	黑白
    Trong trẻo	通透
    Của tôi	我的
    CÓ SẴN	内置
    CỦA TÔI	我的
    MẶC ĐỊNH	默认
    LUT CỦA TÔI	我的 LUT
    Không LUT	无 LUT
    Tắt LUT	关闭 LUT
    + Thêm LUT	+ 添加 LUT
    Khung ảnh	相框
    Hiệu ứng chụp và âm thanh	拍摄效果与声音
    Siêu nhanh · ISP máy	极速 · 系统 ISP
    Đã tắt Chụp nhanh	已关闭极速抓拍
    Phơi sáng kép	双重曝光
    Thiếu sáng	夜景
    Phơi sáng lâu	长曝光
    Hẹn giờ	定时
    Lưới bố cục	构图网格
    Âm thanh chụp	快门声
    Hiệu ứng chụp	拍摄效果
    Dấu chìm	水印
    Thư viện	相册
    Bật	开启
    Tắt	关闭
    Lưu	保存
    Huỷ	取消
    Xoá	删除
    Đổi tên	重命名
    Hoàn tất	完成
    Dừng	停止
    Đã hủy chụp	已取消拍摄
    Đủ Sáng	光线充足
    Sáng vừa	光线适中
    Thiếu sáng nhẹ	微弱光线
    Tối	暗光
    Sáng	亮
    Nhạt	柔和
    Đậm	浓郁
    Đang xử lí {0}%	处理中 {0}%
    Đang chụp {0}/{1}	拍摄中 {0}/{1}
    Đang xử lí	处理中
    Đang xử lí ảnh	正在处理照片
    Chuẩn bị	准备中
    Đang lấy nét…	正在对焦…
    Đang dừng…	正在停止…
    Ghép các khung	合成帧中
    Cân sáng và màu	均衡光影与色彩
    Khử nhiễu, giữ chi tiết	降噪并保留细节
    Làm nét	锐化处理
    giây	秒
    Đèn dây tóc	白炽灯
    Huỳnh quang	荧光灯
    Huỳnh quang ấm	暖荧光灯
    Nắng	晴天
    Trời mây	阴天
    Hoàng hôn	日落
    Bóng râm	阴影
    Cần cấp quyền Camera để sử dụng Hassle Kam.	需要相机权限才能使用 Hassle Kam。
    Flash: tắt	闪光灯：关
    Flash: bật (đèn chớp khi chụp)	闪光灯：开
    Flash: luôn bật (đèn sáng liên tục)	闪光灯：常亮
    Ảnh không khung	无相框照片
    Ảnh có khung	带相框照片
    Lưu ảnh khung	保存相框照片
    Cổ điển	经典
    Dải thông số	参数条
    Logo + tên máy	标志 + 机型
    Chỉ logo	仅标志
    Nền màu ảnh	照片取色背景
    Quay lại giao diện XPAN	返回 XPAN 界面
    Giao diện Hasselblad X2D II	Hasselblad X2D II 界面
    Màn chập	快门帘
    Rửa film	胶片冲洗
    Chụp thất bại	拍摄失败
    Đang chụp, thử lại sau giây lát	正在拍摄，请稍后再试
       Cảm biến 	   传感器 
       HQ (độ phân giải tối đa): 	   HQ（最高分辨率）：
     (chế độ tối đa)	（最高模式）
     (danh sách độ phân giải cao)	（高分辨率列表）
     · Mở: 	 · 打开方式：
     — lần sau sẽ dùng LUNA Night của app	 — 下次将使用应用内置 LUNA Night
    Burst 4–5 khung: tắt ANR phần cứng và luôn ghép đa khung ở mọi mức sáng, dùng được mọi ống kính.	4–5 帧连拍：关闭硬件 ANR，在任何光线与镜头下均执行多帧合成。
    Bật công tắc để chụp ra ảnh có khung + dấu chìm, tắt để chỉ lưu ảnh sạch. Chọn kiểu khung bên dưới.	开启后保存带相框与水印的照片，关闭仅保存纯净照片。可在下方选择相框样式。
    Bật · chờ ảnh thứ hai	开启 · 等待第二张
    Bật · chụp ảnh thứ nhất	开启 · 拍摄第一张
    Bật: chụp thiếu sáng bằng chế độ đêm / AI của chính máy (màu và độ sạch giống app camera gốc) nếu hãng máy cho app ngoài dùng; chỉ ra 1 ảnh, bỏ qua ghép LUNA. Máy không hỗ trợ thì tự dùng LUNA Night.	开启：若系统开放接口，则调用手机原生夜景/AI（跳过 LUNA 合成）；不支持时自动切换为 LUNA Night。
    Bỏ qua: 	已跳过：
    Bộ lọc có sẵn không đổi tên được. Bấm nút Chỉnh sửa rồi "Lưu thành bộ lọc" để tạo bộ lọc riêng.	内置滤镜不可重命名。请点击“编辑”后再点击“保存为滤镜”创建自定义滤镜。
    Bộ lọc {0}	滤镜 {0}
    Bộ màu AI LUNA. 4I linh hoạt	灵活的 LUNA. 4I AI 色彩风格
    Camera ID hệ thống: 	系统相机 ID：
    Camera bị ngắt	相机连接已断开
    Chưa có ảnh nào, và không mở được ứng dụng Thư viện	暂无照片，且无法打开相册应用
    Chạm để xem LUNA. 4I giúp cải thiện ảnh như thế nào	点击了解 LUNA. 4I 如何提升画质
    Chạm để xem thông số các camera sau của máy.	点击查看设备后置镜头规格。
    Chế độ đêm của máy không chụp được	手机原生夜景模式无法拍摄
    Chế độ đêm của máy không trả ảnh (quá giờ)	手机原生夜景模式超时未返回照片
    Chế độ đêm của máy lỗi ({0}): đã chuyển về LUNA Night của app, hãy chụp lại	手机夜景模式出错 ({0})：已切换至 LUNA Night，请重新拍摄
    Chỉ có ở giao diện 4:3 (menu nút XPAN ▸ 4:3). Bật: vuốt bánh xe sang phải / trái để lấy nét tay (vuốt sang trái hết cỡ để về tự động lấy nét). Tắt: vuốt bánh xe để chỉnh EV (phải = sáng hơn).	仅限 4:3 界面（XPAN 菜单 ▸ 4:3）。开启：拨轮控制手动对焦（滑到最左恢复 AF）；关闭：调节曝光补偿 EV。
    Chỉ hoạt động nếu ống kính hỗ trợ RAW. Tốn thêm dung lượng.	仅当镜头支持 RAW 时生效，会占用更多存储空间。
    Chỉ hỗ trợ LUT 3D (LUT_3D_SIZE), không hỗ trợ LUT 1D	仅支持 3D LUT (LUT_3D_SIZE)，不支持 1D LUT
    Chỉ áp dụng ở chế độ UP. Bật: ghép các khung đã qua khử nhiễu/làm nét của máy (làm nét sau ghép nhẹ hơn). Tắt: ghép khung thô, app tự xử lí.	仅适用于 UP 模式。开启：合成经手机处理后的帧；关闭：合成原始帧并由应用自行处理。
    Chỉ ảnh đã cắt 65:24, sạch, không chữ.	仅保存 65:24 裁切原图，无边框无文字。
    Chọn 1 kiểu — chạm vào hình để đổi	选择一种样式 — 点击图片切换
    Chọn Tự động hoặc thử từng phương án để so sánh (gắn hậu tố _EXT / _RAW1X / _BURST).	选择“自动”或手动切换各方案进行对比（文件名附加 _EXT / _RAW1X / _BURST）。
    Chọn cách máy phản hồi và tiếng chụp khi bấm chụp.	选择按下快门时的交互动画与音效。
    Chụp ngay, màn hình nháy đen một phát kèm tiếng. Bấm liên tiếp được, không chờ.	即时拍摄，屏幕黑闪并伴随快门声，可连续快拍无需等待。
    Chụp nhanh bật: ưu tiên tốc độ tối đa · dùng ISP của máy	极速抓拍已开启：极速响应 · 调用设备 ISP
    Cân bằng ánh sáng theo môi trường	智能环境光平衡
    Cần gạt · tối đa 10s	拨杆 · 最长 10 秒
    Da đào, mềm	柔和桃肌
    Dải trắng mỏng, thông số bên phải.	纤细白边，参数位于右侧。
    Dấu chìm (ảnh có khung)	水印（相框照片）
    Dấu chìm: {0}	水印：{0}
    Extensions không chụp được trên ống kính này — đã chuyển về LUNA.4I	当前镜头不支持 Extensions — 已切换至 LUNA.4I
    Extensions: gọi thẳng lõi MFNR + HDR chính hãng của máy (nhanh, sạch như app gốc nếu máy mở).	Extensions：直接调用厂商原生 MFNR + HDR 管线（若系统开放则速度快、画质纯净）。
    File LUT có số không hợp lệ	LUT 文件包含无效数值
    File quá lớn (tối đa 25 MB)	文件过大（最大 25 MB）
    Ghi đè bằng chỉnh sửa hiện tại	以当前参数覆盖
    Ghép LUNA.4I không thành công — đã lưu ảnh 1 khung	LUNA.4I 合成失败 — 已保存单帧照片
    Ghép không thành công (lỗi căn chỉnh hoặc thiếu bộ nhớ) — đã lưu ảnh 1 khung	合成失败（对齐错误或内存不足）— 已保存单帧照片
    Ghép không thành công: chỉ nhận được 1 khung — đã lưu ảnh thường	合成失败：仅收到 1 帧 — 已保存普通照片
    Giả lập máy ảnh	相机模拟
    Giả lập máy ảnh: tiếng cửa trập hoặc màn chập theo hiệu ứng đã chọn. Oppo shutter: một tiếng chụp chung cho mọi hiệu ứng.	相机模拟：按所选动效匹配快门声。Oppo shutter：所有动效共用统一快门声。
    Giảm nhiễu hạt nhưng không làm bệt ảnh	纯净降噪且保留细节
    Giữ chắc máy hoặc đặt lên chân máy · bấm nút chụp để dừng sớm	稳持手机或使用三脚架 · 点击快门提前结束
    Giữ điện thoại ổn định · bấm nút chụp để dừng	请保持手机稳定 · 点击快门停止
    HASSELBLAD giữa, thông số dưới.	HASSELBLAD 居中，参数在下方。
    HQ RAW không dùng được (máy chưa cho đủ dữ liệu RAW) — đã ghép bằng ảnh JPEG	HQ RAW 不可用（RAW 数据不足）— 已改用 JPEG 合成
    Hiện ở dòng thông số của ảnh có khung. Để trống sẽ dùng tên mặc định.	显示在相框参数栏中，留空则使用默认型号名称。
    Hiệu ứng chụp: {0}	拍摄动效：{0}
    Hoạt động mượt mà trên cả ảnh thường, ảnh chất lượng cao (HQ / UP) lẫn chế độ chụp nhanh để bạn bấm là có ảnh đẹp.	在普通、高画质 (HQ / UP) 与极速抓拍模式下均流畅运行，随手拍出好片。
    Hãy chọn bộ lọc này trước, chỉnh sửa rồi mới ghi đè.	请先选中此滤镜并调整后再覆盖。
    Hẹn giờ: giữ cán gạt xoay lên để lên dây (tối đa 10s), bấm trục để bắt đầu	定时拍摄：向上拨动拨杆上弦（最长 10 秒），按下轴心开始
    ID ẩn hướng 270° (nghi camera trước/phụ)	隐藏 ID（270° 方向，疑似前置/辅助镜头）
    ID ẩn không hỗ trợ chụp thường	隐藏 ID（不支持标准拍照）
    ID ẩn kích thước cảm biến ảo quá nhỏ	隐藏 ID（虚拟传感器尺寸过小）
    ID ẩn tiêu cự bất thường ({0}mm)	隐藏 ID（焦距异常 {0}mm）
    In chữ LUNA ở góc trên-trái ảnh chất lượng cao, nằm trong ảnh với mọi kiểu khung.	在所有相框样式的高画质照片左上角印制 LUNA 标识。
    Không có khung nào để ghép	没有可用于合成的图像帧
    Không có khung ảnh để ghép Panorama	没有可用于拼接全景的画面帧
    Không có ảnh thứ nhất — đã lưu ảnh thứ hai	缺少第一张照片 — 已保存第二张
    Không lưu được ảnh khung: {0}	无法保存相框照片：{0}
    Không mở được bộ chọn file	无法打开文件选择器
    Không mở được camera {0} (lỗi {1})	无法打开相机 {0}（错误 {1}）
    Không mở được camera {0}: {1}	无法打开相机 {0}：{1}
    Không mở được ảnh	无法打开照片
    Không mở được ống kính {0}	无法打开镜头 {0}
    Không mở được ứng dụng Thư viện	无法打开相册应用
    Không nhận được khung nào khi chụp thiếu sáng	弱光拍摄未收到任何帧
    Không phải file LUT .cube	不是 .cube 格式的 LUT 文件
    Không thêm được LUT: {0}	无法添加 LUT：{0}
    Không thể chụp Extensions: {0}	Extensions 拍摄失败：{0}
    Không thể chụp thiếu sáng: {0}	弱光拍摄失败：{0}
    Không thể chụp: {0}	无法拍摄：{0}
    Không tìm thấy camera sau trên thiết bị	设备上未找到后置相机
    Không tạo được file trong thư viện	无法在相册中创建文件
    Không tạo được phiên camera cho ống kính {0}	无法为镜头 {0} 创建相机会话
    Không tạo được ảnh khung	无法生成相框照片
    Không đọc được file	无法读取文件
    Không đọc được khung	无法读取图像帧
    Không đọc được khung Panorama	无法解码全景帧
    Không đọc được khung đầu	无法读取第一帧
    Không đọc được ảnh gốc	无法读取原始照片
    Không đọc được ảnh thứ nhất	无法读取第一张照片
    Không đọc được ảnh từ chế độ đêm của máy	无法读取手机夜景模式输出的照片
    Không đủ khung căn chỉnh được cho vệt sáng	光轨合成的有效对齐帧不足
    Không đủ khung hợp lệ để ghép Panorama	有效对齐帧不足，无法拼接全景
    Kiểu hiệu ứng khi đổi ống kính (góc rộng / 1× / tele).	切换镜头（广角 / 1× / 长焦）时的过渡动效。
    Kích thước LUT không hợp lệ ({0})	无效的 LUT 尺寸 ({0})
    LUNA Night: ghép {0} khung, bỏ {1} · mỗi khung {2} · ISO {3}⏎	LUNA Night：合成 {0} 帧，舍弃 {1} 帧 · 每帧 {2} · ISO {3}⏎
    LUNA. 4I là bộ xử lí ảnh thế hệ mới của Hassle Kam., giúp ảnh chụp sạch hơn, rõ nét tự nhiên và có màu sắc giàu cảm xúc mà vẫn giữ tốc độ chụp nhanh.	LUNA. 4I 是 Hassle Kam. 新一代影像引擎，在保持疾速响应的同时带来更纯净的画面、自然锐度与富有情绪的色彩。
    LUT có nhiều dữ liệu hơn khai báo	LUT 数据量超出声明值
    LUT thiếu dữ liệu ({0}/{1} điểm)	LUT 数据不完整 ({0}/{1} 点)
    Live Art bật · đã tắt {0}	Live Art 已开启 · 已关闭 {0}
    Live Art không có trong ảnh này: {0}	此照片未包含 Live Art：{0}
    Live Art: ảnh thường sẽ kèm ~3s chuyển động	Live Art：普通照片将附带约 3 秒动态影像
    Logo HASSELBLAD · Create to Inspire trong ảnh, không mã máy.	画面内印制 HASSELBLAD · Create to Inspire 标志，不显示机型。
    Làm sạch các hạt nhiễu ở vùng tối và mảng màu trơn, đồng thời giữ lại trọn vẹn chi tiết thật như sợi tóc, vân vải hay chữ viết.	清除暗部与纯色区域噪点，同时完整保留发丝、织物纹理与文字等真实细节。
    Lưu thêm bản không cắt 65:24, không áp bộ lọc.	同时保存未裁切 65:24、未套用滤镜的原始全画幅照片。
    Lỗi camera ({0})	相机错误 ({0})
    Lỗi chụp ({0})	拍摄错误 ({0})
    Lỗi mở phiên đêm ({0})	夜景会话错误 ({0})
    Lỗi tạo phiên camera: {0}	相机会话错误 ({0})
    Lỗi xem trước ({0})	预览错误 ({0})
    Lỗi xem trước: {0}	预览错误：{0}
    Lỗi xử lý ảnh: {0}	图像处理错误：{0}
    MediaStore không mở được luồng ghi cho {0}	MediaStore 无法为 {0} 打开写入流
    Màu chân thực	真实色彩
    Máy chặn app bên thứ ba mở ống kính {0}mm (ID {1}); 	系统限制第三方应用调用 {0}mm 镜头 (ID {1})；
    Máy không cho app mở chế độ đêm riêng	系统不允许应用开启原生夜景模式
    Máy không cho chụp độ phân giải tối đa cùng xem trước — chuyển sang HQ ghép nhiều khung.	设备不支持预览同时拍摄最高分辨率 — 已切换至多帧 HQ。
    Máy không chụp được ở chế độ đêm riêng	设备无法在原生夜景模式下拍摄
    Máy không hỗ trợ chế độ đêm riêng	此设备不支持原生夜景模式
    Máy không mở chế độ đêm riêng cho app ngoài — dùng LUNA Night của app	设备未向第三方开放原生夜景 — 改用应用 LUNA Night
    Máy đang vững · bấm nút chụp để dừng sớm	机身稳定 · 点击快门可提前结束
    Mỗi lần chỉ thêm tối đa {0} LUT, đã bỏ qua {1} file	每次最多添加 {0} 个 LUT，已跳过 {1} 个文件
    Mức phần cứng Camera2: 	Camera2 硬件级别：
    Nhấn tăng hoặc giảm âm lượng như nút chụp thật.	按音量加/减键即可像实体快门一样拍照。
    Nhập file .cube	导入 .cube 文件
    Nền mờ theo màu ảnh, logo HASSELBLAD trên, tên máy + thông số dưới.	依照片主色虚化背景，上方 HASSELBLAD 标志，下方机型与参数。
    Phiên bản màu xanh rêu của giao diện X2D II (thân, khối màn hình, phím, nút tiêu cự, tay cầm). Tắt: đen xám như mặc định. Áp dụng khi đóng Cài đặt.	X2D II 界面的苔藓绿配色版本。关闭恢复默认深灰，关闭设置后生效。
    Phát lại hoạt ảnh chào mừng Yume. và chọn chế độ	重新播放 Yume. 欢迎动画与模式选择
    Phát tiếng “tách” khi chụp.	拍照时播放机械快门声。
    Phơi sáng kép chỉ dùng ở chế độ ảnh thường: hãy tắt Chụp nhanh / HQ / Night ART / Live Art trước	双重曝光仅支持普通模式：请先关闭极速抓拍 / HQ / Night ART / Live Art
    Phơi sáng kép: chụp ảnh thứ nhất	双重曝光：请拍摄第一张
    Phơi sáng {0}s · {1} khung	曝光 {0}秒 · {1} 帧
    RAW 1× HDR+: chụp 4–5 khung RAW và ghép 1× bằng Catmull-Rom 4×4, triệt tiêu hoàn toàn đốm ANR.	RAW 1× HDR+：连拍 4–5 帧 RAW 并通过 Catmull-Rom 4×4 合成，彻底消除 ANR 斑点。
    Rực rỡ thông minh	智能鲜明
    Rực, mịn	明艳细腻
    S/ISO thủ công: EV tạm không có tác dụng.	手动 S/ISO 状态下，EV 调节暂不生效。
    Slide đậm	浓郁反转片
    Thiếu dòng LUT_3D_SIZE	缺少 LUT_3D_SIZE 行
    Thiếu phiên LUNA Night	缺少 LUNA Night 会话
    Thiếu phiên phơi sáng lâu	缺少长曝光会话
    Thuật toán xử lí hình ảnh: LUNA. 4I	图像处理引擎：LUNA. 4I
    Trộn phơi sáng kép không thành công — đã lưu ảnh thứ hai	双重曝光融合失败 — 已保存第二张照片
    Tên bộ lọc mới	新滤镜名称
    Tên máy | logo HASSELBLAD in ngay trong ảnh, không nền.	机型 | HASSELBLAD 标志直接印于画面内，无底框。
    Tích hợp sẵn 3 phong cách màu AI: Hassle Cinema (điện ảnh sâu lắng, bụi bặm), Vibrant (rực rỡ hài hòa theo bối cảnh) và Real Color (màu chân thực gần với mắt nhìn nhất).	内置 3 种 AI 色彩：Hassle Cinema（深邃电影感）、Vibrant（场景自适应鲜明）与 Real Color（真实自然色彩）。
    Tăng độ rõ ở những đường nét thật của chủ thể, hạn chế viền trắng khó chịu hay cảm giác bị chỉnh quá tay.	增强主体真实轮廓，避免白边与过度锐化感。
    Tắt mọi âm thanh khi điện thoại ở chế độ im lặng hoặc rung.	手机处于静音或震动模式时关闭所有声音。
    Tắt: chỉ lưu ảnh đã cắt 65:24, không khung, không chữ.	关闭：仅保存 65:24 裁切照片，无边框、无文字。
    Tự nhận biết cảnh nắng gắt, trong nhà hay thiếu sáng để giảm cháy sáng ở vùng đèn/trời và giữ vùng tối sâu, rõ khối.	智能识别强光、室内与弱光场景，抑制高光过曝并保留深邃暗部层次。
    Tự động: ưu tiên Camera2 Extensions (AUTO/HDR) -> RAW 1× HDR+ -> Burst 4–5 khung tắt ANR.	自动：优先 Camera2 Extensions (AUTO/HDR) -> RAW 1× HDR+ -> 关 ANR 4–5 帧连拍。
    Viền rộng, logo XPAN góc trái.	宽边相框，左下角 XPAN 标志。
    Viền trắng kèm watermark thông số máy.	白色边框配机型参数水印。
    Vệt sáng không thành công (lỗi căn chỉnh hoặc thiếu bộ nhớ) — đã lưu ảnh 1 khung	光轨合成失败（对齐错误或内存不足）— 已保存单帧
    Vệt sáng không thành công: chỉ nhận được 1 khung — đã lưu ảnh thường	光轨合成失败：仅收到 1 帧 — 已保存普通照片
    Vệt sáng · bấm để dừng	光轨 · 点击停止
    Xem lại các thay đổi của phiên bản {0}	查看 {0} 版本的更新内容
    Xem lại hiệu ứng khởi động	重播启动动画
    Xoá LUT	删除 LUT
    Xoá "{0}"?	确定删除“{0}”吗？
    Xoá bộ lọc	删除滤镜
    Xử lí nhanh trên mọi chế độ chụp	全模式疾速处理
    camera ngoài	外接相机
    camera trước / không rõ hướng	前置相机 / 朝向未知
    chờ {0}s · tone {1}s · khử nhiễu {2}s · làm nét {3}s · xử lí+lưu {4}s	等待 {0}s · 色调 {1}s · 降噪 {2}s · 锐化 {3}s · 保存 {4}s
    có	是
    cần Android 12+	需要 Android 12+
    decodeRegion trả về null	decodeRegion 返回空值
    dựng khung hình video lỗi	构建视频帧失败
    khung RAW lệch tỉ lệ so với JPEG	RAW 帧比例与 JPEG 不一致
    khung không cùng kích thước	各帧尺寸不一致
    không	否
    không có	无
    không có bảng luồng ảnh	无流配置表
    không có kích thước JPEG	无可用 JPEG 尺寸
    không có kích thước xem trước	无可用预览尺寸
    không có tiêu cự	无焦距信息
    không ghép được Motion Photo (JPEG lạ hoặc XMP quá lớn)	无法合成动态照片（非标准 JPEG 或 XMP 过大）
    không giải mã được JPEG chuẩn	无法解码基准 JPEG
    không hỗ trợ cỡ {0}x{1}	不支持 {0}x{1} 尺寸
    không mở được ảnh để ghi	无法打开照片进行写入
    không thu đủ khung hình cho clip	片段采集帧数不足
    không đọc lại được ảnh để ghép	无法重新读取照片进行合并
    máy không cho đọc thông số	无法读取相机参数
    máy không có bộ mã hoá H.264	设备无 H.264 编码器
    máy không mã hoá được video H.264	设备无法编码 H.264 视频
    máy không mở cho app	系统未向应用开放
    mã hoá video lỗi ({0})	视频编码失败 ({0})
    trực tiếp	直接调用
    vùng cắt RAW quá nhỏ	RAW 裁切区域过小
    {0} {1}k: căn {2} ghép {3} nét {4} nén {5} = {6}s	{0} {1}帧: 对齐 {2} 合成 {3} 锐化 {4} 编码 {5} = {6}s
    {0} — có thể cầm máy tự do	{0} — 现在可自由移动手机
    {0}: không ra video	{0}：未生成视频
    Âm thanh chụp: {0}	快门音效：{0}
    Âm thanh khoá nét như máy ảnh cơ.	如机械相机般的合焦锁定提示音。
    Đang xử lý LUT, vui lòng chờ…	正在处理 LUT，请稍候…
    Đen trắng, hạt	黑白胶片颗粒
    Điện ảnh sâu	深邃电影感
    Đã cập nhật bộ lọc "{0}"	已更新滤镜“{0}”
    Đã lưu bộ lọc "{0}". Giữ vào tên bộ lọc để đổi tên hoặc xoá.	已保存滤镜“{0}”。长按滤镜名称可重命名或删除。
    Đã lưu ảnh chính, nhưng lỗi 	主照片已保存，但出现错误：
    Đã lưu ảnh có khung vào Pictures/Xpan-Mode	相框照片已保存至 Pictures/Xpan-Mode
    Đã thêm {0} LUT	已添加 {0} 个 LUT
    Đã thêm {0} LUT, {1} file lỗi: {2}	已添加 {0} 个 LUT，{1} 个失败：{2}
    Đã trộn hai lần phơi sáng	已融合两次曝光
    Đã tắt Live Art (HQ / RAW / UP không đi cùng Live Art)	已关闭 Live Art（无法与 HQ / RAW / UP 同时使用）
    Đã tắt Live Art (không đi cùng Night ART)	已关闭 Live Art（无法与 Night ART 同时使用）
    Đã tắt chế độ chất lượng cao (phơi sáng lâu dùng bộ ghép riêng)	已关闭高画质模式（长曝光使用独立合成器）
    Đã tắt chế độ chất lượng cao (thiếu sáng dùng bộ ghép riêng)	已关闭高画质模式（弱光使用独立合成器）
    Đã tắt hẹn giờ	已关闭定时拍摄
    Đã tắt phơi sáng kép	已关闭双重曝光
    Đã tắt phơi sáng lâu (HQ dùng bộ ghép riêng)	已关闭长曝光（HQ 使用独立合成器）
    Đã tắt phơi sáng lâu (không đi cùng thiếu sáng)	已关闭长曝光（无法与弱光同时使用）
    Đã tắt thiếu sáng (HQ dùng bộ ghép riêng)	已关闭弱光模式（HQ 使用独立合成器）
    Đã tắt thiếu sáng (không đi cùng phơi sáng lâu)	已关闭弱光模式（无法与长曝光同时使用）
    Đã tắt vệt sáng (HQ không dùng cùng vệt sáng)	已关闭光轨（无法与 HQ 同时使用）
    Đã tắt vệt sáng (không đi cùng thiếu sáng)	已关闭光轨（无法与弱光同时使用）
    Đã xoá LUT "{0}"	已删除 LUT“{0}”
    Đèn đêm, quầng đỏ	夜景红晕
    Đóng băng khung, âm bản → xám → ảnh bay về album. Chờ xử lý xong mới chụp tấm tiếp.	定格画面、负片→灰度→飞入相册，处理完成后可拍下一张。
    Đặt máy lên chân đế hoặc chỗ vững, bấm chụp rồi bấm lại để dừng	将手机置于三脚架或稳固平面，点击开始、再次点击停止
    Đổi tên LUT	重命名 LUT
    Đổi tên bộ lọc	重命名滤镜
    Độ nét tự nhiên, không bị gắt giả	自然锐度，拒绝生硬
    đang dùng zoom của camera chính nên có thể chỉ là crop, không phải tele thật.	正在使用主摄变焦，可能为数码裁切而非真长焦。
    Ảnh 1/2 · giờ chụp ảnh thứ hai	第 1/2 张完成 · 请拍摄第二张
    Ảnh này đã có khung rồi	该照片已带有相框
    Ảnh động · ~3s	动态照片 · 约 3 秒
    ảnh gốc: 	原图：
    ẩn: trùng tiêu cự	已隐藏：焦距重复
    ẩn: độ phân giải thấp (mono/macro/depth)	已隐藏：低分辨率（黑白/微距/景深）
    Ống kính này không cho app chỉnh tay tốc độ/ISO.	此镜头不允许应用手动设置快门/ISO。
    Ống kính này không có RAW	此镜头不支持 RAW
    Ống kính này không lấy nét tay được	此镜头不支持手动对焦
    Ống kính đang chọn không có RAW	当前所选镜头不支持 RAW
    Ống kính đang chọn không có đèn flash	当前所选镜头没有闪光灯
    Ống kính đọc được: 	已识别镜头：
    Khác	更多
    Khung · Âm thanh · Hẹn giờ · Lưới	相框 · 音效 · 定时 · 网格
    Chạm mũi tên để đổi hướng	点击箭头切换方向
    Sửa lỗi treo 13% khi lưu ảnh	修复保存照片卡在 13% 的问题
    Khắc phục triệt để tình trạng đứng tiến trình lưu ở chế độ Thường và Chụp nhanh.	彻底解决普通模式与极速模式下保存进度停滞不前的问题。
    Tương thích Oppo & Samsung	适配 Oppo 与 Samsung 机型
    Tách riêng bộ đọc Camera2 cho ColorOS & OneUI, giữ nguyên độ ổn định các dòng máy khác.	为 ColorOS 与 OneUI 独立分离 Camera2 读取配置，不影响其他机型稳定性。
    Nhập tối đa 10 LUT mỗi lần	单次最多导入 10 个 LUT
    Nâng giới hạn nhập file .cube từ 2 lên 10 LUT/lần, kiểm tra an toàn chống văng app.	将每次导入 .cube 文件上限从 2 个提升至 10 个，并加入防闪退安全校验。
    Tối ưu tốc độ xử lý ảnh	优化图像处理速度
    Tăng tốc bộ lọc màu AI và lược bỏ bước thừa cho bộ lọc thường & LUT để lưu nhanh hơn.	加速 AI 色彩滤镜，并为普通滤镜与 LUT 精简冗余步骤以加快保存。
    Đồng bộ màu xem trước & ảnh lưu	取景预览与成片色彩 1:1 一致
    Giữ chuẩn màu và tông sắc của bộ lọc thông thường cùng LUT 3D giống hệt khung ngắm.	让普通滤镜与 3D LUT 的成片色彩和影调与取景画面完全一致。
    Cập nhật & Ổn định hệ thống	更新与系统稳定性
    Tối ưu đa luồng, bộ nhớ đệm LUT và tự động kiểm tra bản cập nhật mới từ xa.	优化多线程性能、LUT 缓存及远程自动检查更新。
    Ngày lễ	节日
    Noel Cổ điển	圣诞经典
    Noel Đỏ lễ hội	圣诞绯红
    Noel Thông & Vàng	圣诞松金
    Noel Tuyết phủ	圣诞飘雪
    Logo luna. ở giữa, thông số phía dưới.	luna. 标志居中，下方显示拍摄参数。
    Dải trắng mỏng, logo luna. trái, thông số phải.	纤细白边，左侧 luna. 标志，右侧拍摄参数。
    Tên máy | logo luna. in ngay trong ảnh, không nền.	机型 | luna. 标志直接印于画面内，无边框。
    Logo luna. · Create your moment trong ảnh, không mã máy.	luna. 标志 · Create your moment 印于画面内，不含机型。
    Nền mờ theo màu ảnh, logo luna. trên, tên máy dưới.	照片取色模糊背景，顶部 luna.，底部机型与参数。
    Khung trắng tuyết, bông tuyết đỏ, tên máy phía dưới.	雪白相框配红色雪花，下方显示机型名称。
    Viền đỏ thẫm lễ hội, chữ vàng ánh kim và tên máy.	节日深红边框，流金点缀与机型名称。
    Nền xanh thông Noel, lá thông vàng, tên máy và thông số.	圣诞松绿底色、金色松枝、机型与拍摄参数。
    Bông tuyết mảnh & tên máy in trong ảnh, không viền.	精致雪花与机型直接印于画面内，无边框。
    Khung ảnh Luna & Giáng sinh	Luna 与圣诞专属相框
    Phân nhóm khung Hasselblad, Luna (logo mới) và Ngày lễ với 4 mẫu khung Noel đặc biệt.	相框分为 Hasselblad、Luna（全新标志）与节日三大类，新增 4 款圣诞相框。
    Hỗ trợ khung cho Live Photo	全面支持实况照片相框
    Mọi kiểu khung mới hoạt động đồng bộ trên tất cả chế độ chụp, bao gồm Live Art / Live Photo.	所有新相框均无缝适配全部拍摄模式，包括 Live Art / 实况照片。
    Sửa lỗi treo 13% & giao diện Intro	修复 13% 卡顿与引导页
    Khắc phục đứng tiến trình lưu ảnh, sửa lệch chữ Intro và nâng cao độ ổn định hệ thống.	彻底解决保存卡在 13%、修复引导页文字偏移并提升整体稳定性。
    Khởi động lại X2D	重启 X2D
    AI Bố cục · Bật	AI 构图 · 开启
    AI Offline trên máy (thêm Gemini API Key để phân tích sâu hơn)	本地离线 AI（填写 Gemini API Key 可启用深度语义分析）
    Bố cục gọn gàng, chủ thể nổi bật	构图简洁，主体突出
    Bố cục đối xứng rõ nét, tập trung chủ thể	对称清晰，视觉聚焦主体
    Di chuyển điện thoại đến vị trí đề xuất	请移动手机至建议位置
    Giữ thiết bị ổn định...	请保持设备稳定...
    Hybrid · Cloud Gemini Vision + AI Offline trên máy	混合模式 · Gemini Vision + 本地离线 AI
    Hủy	取消
    LUNA. FRAME AI Key (Tùy chọn)	LUNA. FRAME AI 密钥（可选）
    Tách nền sạch sẽ, loại bỏ chi tiết thừa	背景干净纯粹，减少干扰元素
    Tái cấu trúc	重新构图
    Xoay dọc máy để chụp đẹp hơn	竖握手机构图更出片
    Xoay ngang máy để chụp rộng hơn	横握手机视野更开阔
    Giữ góc này	保持当前
    Chân dung dáng đứng, chụp dọc nổi bật hơn	人像竖拍更突出主体
    Chủ thể vươn cao, chụp dọc lấy trọn chiều sâu	高大主体竖拍更具纵深感
    Bố cục dọc gọn gàng, tôn chủ thể hơn	竖构图更简洁聚焦主体
    Đường chân trời rộng, chụp ngang thoáng đãng hơn	开阔地平线横拍更舒展
    Khung ngang cân đối chủ thể và không gian	横构图更好平衡主体与空间
    Bối cảnh trải rộng, chụp ngang giàu chiều sâu hơn	宽广场景横拍更有层次感
    Chân dung cận cảnh	特写人像
    Đô thị hiện đại	现代都市
    Chân dung trong trẻo	清透人像
    Chân dung điện ảnh	电影感人像
    Tông ấm rực film	浓郁暖调胶片
    Cảnh sắc đậm đà	浓郁风光
    Đơn sắc tối giản	极简黑白
    Tương phản kịch tính	戏剧高反差
    Ánh sáng dịu nhẹ	柔和自然光
    Xoay trái {0}° cho thẳng	向左旋转 {0}° 保持水平
    Xoay phải {0}° cho thẳng	向右旋转 {0}° 保持水平
    Nghiêng +{0}° góc nghệ thuật	倾斜 +{0}° 创意构图
    Nghiêng -{0}° góc nghệ thuật	倾斜 -{0}° 创意构图
    Hạ thấp máy, hướng lên nhẹ	降低机位，微微仰拍
    Nâng cao máy, góc 45°	抬高机位，45° 俯拍
    Giữ máy ngang tầm mắt	保持平视机位
    Góc nghiêng nghệ thuật chuẩn	创意倾斜角度到位
    Góc máy chuẩn	机位角度精准
    Tập trung chủ thể, bố cục gọn gàng	主体居中，画面平衡利落
    Tỷ lệ 1/3 hài hòa, chủ thể nổi bật	三分法构图和谐，主体鲜明
    Xóa	清除
    Đang chuẩn bị khung ngắm, vui lòng thử lại	正在准备取景器，请重试
    Đường dẫn rõ ràng, bố cục cân bằng	引导线清晰，构图均衡
    Để trống để dùng 100% AI Offline. Nhập Gemini API Key nếu muốn bật thêm phân tích ngữ nghĩa Cloud AI.	留空即使用 100% 本地离线 AI；输入 Gemini API Key 可开启云端视觉语义分析。
    Hỗ trợ ID camera Oppo & Samsung	支持 Oppo 与三星相机 ID
    Nhận diện và tối ưu ID ống kính vật lý cho các dòng máy Oppo và Samsung.	针对 Oppo 与三星机型优化物理镜头 ID 识别与调用表现。
    Animation Hasselblad X2D II	哈苏 X2D II 启动动画
    Nút nguồn giữ khởi động X2D II với hiệu ứng ánh sáng logo H & HASSELBLAD mượt mà.	长按电源快门启动 X2D II，呈现流畅的 H 与 HASSELBLAD 金属光影动画。
    Watermark mới & hỗ trợ Live Photo	全新水印与实况照片支持
    Thêm khung Luna (logo mới) và 4 mẫu Giáng sinh, hoạt động đồng bộ trên cả Live Photo.	新增 Luna（新标志）与 4 款圣诞相框，全面同步支持实况照片。
    Nhập 10 LUT 3D cùng lúc	单次导入 10 个 3D LUT
    Cho phép thêm tối đa 10 tệp .cube mỗi lần kèm đồng bộ màu xem trước 1:1 chuẩn xác.	单次最多可导入 10 个 .cube 文件，并保持预览与成片 1:1 色彩精准一致。
    Xử lý ảnh nhanh hơn 1,5 lần	图像处理提速超 1.5 倍
    Tối ưu thuật toán xử lý hình ảnh và bộ lọc màu giúp tốc độ lưu ảnh nhanh hơn 1,5 lần.	全面优化图像管线与色彩滤镜算法，处理与保存速度提升超过 1.5 倍。
    Sửa lỗi tải ảnh & ổn định hệ thống	修复图片加载问题与稳定性提升
    Khắc phục triệt để lỗi load ảnh, treo tiến trình lưu ảnh và tăng độ mượt khi chụp liên tục.	彻底修复相册加载异常与保存卡顿问题，提升连拍流畅度。
    Tinh chỉnh giao diện (UI) mới	全新界面 (UI) 优化
    Làm mới giao diện, bộ ảnh Intro mùa đông và màn Tham gia nhóm mở trực tiếp liên kết Zalo.	打磨整体视觉界面、更新冬季引导页样片，并重设计一键直达 Zalo 的加入群组界面。
    + Thêm vào màn hình	+ 添加到桌面
    Giữ màn hình chính để thêm	长按主屏幕即可添加
    Mở nhanh XPAN, X2D II, FAST, HQ	快捷打开 XPAN、X2D II、FAST、HQ
    Mở nhanh chế độ chụp, xem ảnh XPAN 65:24 và xoay chọn màu ngay ngoài màn hình chính.	在主屏幕一键启动拍摄模式、预览 XPAN 65:24 照片并旋转切换色彩。
    Thêm Widget ở màn hình chính	添加主屏幕小组件
    Trắng	白色
    Xoay vòng chọn màu & chụp nhanh	旋转选色并快速抓拍
    Đen	黑色
    Ảnh XPAN 65:24 gần nhất & EXIF	最新 XPAN 65:24 照片与 EXIF
    Tham gia nhóm	加入群组
    Cộng đồng chính thức	官方社区
    Nhóm Zalo Hassle Kam.	Hassle Kam. Zalo 群组
    Nhận bản cập nhật mới nhất, chia sẻ ảnh và trao đổi trực tiếp.	获取最新版本更新、分享摄影作品并直接交流。
    Quét mã QR	扫描二维码
    Không tìm thấy ứng dụng để mở liên kết	未找到可打开该链接的应用
    Khởi động Hasselblad X2D II	哈苏 X2D II 启动动画
    Thêm nút nguồn giữ để khởi động X2D II kèm hiệu ứng ánh sáng logo H & HASSELBLAD mượt mà.	长按电源快门启动 X2D II，呈现流畅的 H 与 HASSELBLAD 金属光影动画。
    Thước cân bằng X2D thích ứng	X2D 自适应双轴水平仪
    Thanh đo cân bằng và hướng máy tự động đảo vai trò linh hoạt theo tư thế cầm ngang hay dọc.	水平与俯仰指示条会根据横屏或竖屏握持姿势自动切换角色。
    Giao diện Intro & Tham gia nhóm mới	全新引导页与加入群组界面
    Làm mới bộ ảnh mùa đông trong Intro và thiết kế lại màn Tham gia nhóm với nút mở nhanh Zalo.	更新引导页冬季样片，并重设计加入群组页面，支持一键直达 Zalo 群组。
    Đồng bộ màu & nhập 10 LUT 3D	1:1 色彩同步与导入 10 个 3D LUT
    Giữ chuẩn màu xem trước 1:1, tăng tốc bộ lọc AI và cho phép nhập tối đa 10 tệp .cube mỗi lần.	精准保持预览与成片 1:1 色彩，加速 AI 滤镜，单次最多支持导入 10 个 .cube 文件。
    Không đủ bộ nhớ để đọc file LUT này	内存不足，无法读取此 LUT 文件
    Máy phản hồi chậm khi chụp — vui lòng bấm chụp lại	相机响应较慢，请重新按下快门
    không hỗ trợ chụp thường	不支持普通拍摄
    Đặt lại nút nguồn & màn hình khởi động X2D II để kiểm tra lại.	重置 X2D II 电源键与开机动画以便重新预览测试。
    Bầu trời & Ngoại cảnh	蓝天与户外
    Chân dung ấm	暖调人像
    Chủ thể đặt điểm 1/3, hậu cảnh thoáng sạch	主体置于三分点，背景简洁通透
    Kéo gần chủ thể bằng tele, loại bỏ chi tiết thừa	长焦拉近主体，去除多余干扰
    Màu sắc rực rỡ	浓郁色彩
    Nắng vàng	黄金时刻
    Sáng lạnh / Tuyết	冷调亮光 / 雪景
    Thiên nhiên	自然绿植
    Thiếu sáng điện ảnh	电影感暗光
    Tiền cảnh tạo chiều sâu, chủ thể nổi bật	前景营造纵深感，主体更加突出
    Tách chủ thể khỏi hậu cảnh, bố cục cân đối	主体与背景分离，构图均衡
    Tách chủ thể khỏi hậu cảnh, bố cục gọn gàng	主体与背景分离，画面干净利落
    Ánh sáng tự nhiên	自然光
    Đã áp dụng bộ lọc	已应用滤镜
    Đêm & Ánh đèn	夜景与灯光
    Đường phố tương phản	高反差街拍
    Kiến trúc & Đường phố	建筑与街景
    """#
}
