extends RefCounted

# Localize only application-owned strings. Session text is passed through as-is.
static var locale := "zh"

static func resolve(saved: Variant, system: String) -> String:
	if saved in ["zh","en"]:
		return saved
	return "zh" if system.to_lower().begins_with("zh") else "en"

static func text(source: String) -> String:
	return EN.get(source,source) if locale == "en" else source

const EN := {
	"来源":"Source", "应用设置":"App Settings", "外观":"Appearance",
	"选择一个桌面应用":"Choose a desktop app", "项目服装":"Project", "成员造型":"Agent",
	"翻领":"Folded collar", "圆领蝴蝶结":"Bow collar", "棕色":"Brown",
	"同项目的所有成员共用这套服装":"All agents in this project share this uniform.",
	"显示位置":"Show location", "重新检测":"Check again", "检测中…":"Checking…", "下载桌面版":"Get desktop", "修复安装":"Repair app",
	"未检测到 %s":"%s not detected", "无法确认安装状态":"Unable to verify installation",
	"内置 Node.js 或连接脚本缺失":"Bundled Node.js or bridge missing",
	"内置辅助程序缺失":"App helper missing", "ThinkRail 缺少内置 Bun":"ThinkRail’s bundled Bun is missing",
	"请启动 Orca 并启用 CLI":"Start Orca and enable its CLI",
	"演示模式无需安装其他应用":"No other apps needed for the demo",
	"请查看应用窗口":"Check the app window", "已定位，请查看应用窗口":"Located. Check the app window.",
	"请启动桌面应用":"Start the desktop app", "已打开应用，请选择会话":"App opened. Select a chat.",
	"本地会话 · 无桌面端时点击复制恢复命令。":"Local · Click to open or copy a resume command.",
	"已复制恢复命令":"Resume command copied", "未找到本地会话索引":"Local session index not found",
	"来源 · ":"Source · ", "（实验）":" (Beta)", "已连接":"Connected", "演示模式 · 未连接真实项目":"Demo · No live projects",
	"已连接 · %s（已测 %s）":"Connected · %s (tested %s)", "未找到 %s CLI，正在重试":"%s CLI not found. Retrying…",
	"请在设置中添加项目目录":"Add a folder in Settings", "版本不兼容，正在重试":"Unsupported version. Retrying…",
	"启用 Orca CLI 后自动连接。":"Enable the Orca CLI to connect automatically.",
	"启动 T3 Code 桌面版，添加项目目录。":"Open T3 Code and add a project folder.",
	"连接桌面版，点击前置 ThinkRail 窗口。":"Connect to the desktop app. Click to show it.",
	"添加目录":"Add folder", "添加项目目录":"Add project folder", "暂无目录":"No folders", "移除目录":"Remove folder",
	"已打开会话链接":"Link opened", "会话没有可用链接":"No link available",
	"已离线，正在重试":"Offline. Retrying…",
	"AI 一小":"AI First Pri", "AI 一小 · 教室设置":"AI First Pri · Settings", "教室设置":"Classroom", "教室设置 · 演示":"Classroom · Demo",
	"项目服装 · ":"Uniform · ", "暂无项目":"No project", "暂无成员":"No student",
	"编辑这位同学的造型  ›":"Edit student appearance  ›", "仅显示需关注":"Needs attention only",
	"最近回复":"Latest reply", "任务":"Task", "悬停任务摘录":"Task excerpts on hover", "开":"On", "关":"Off", "大小  %d%%":"Zoom  %d%%",
	"上一页":"Previous", "下一页":"Next", "%d / %d 个项目     第 %d / %d 页":"Projects  %d / %d     Page  %d / %d",
	"暂无待办 · 查看全部":"Show all", "收起 ":"Fold ", "  %d人待关注":"  ·  %d pending",
	"上衣":"Shirt", "裤子":"Pants", "鞋子":"Shoes", "橄榄绿":"Olive", "浅蓝":"Blue", "砖红":"Brick",
	"海军蓝":"Navy", "松绿":"Pine", "姜黄":"Gold", "丁香紫":"Lilac", "卡其":"Khaki", "牛仔蓝":"Denim",
	"藏青":"Midnight", "苔绿":"Moss", "棕皮鞋":"Brown leather", "帆布鞋":"Canvas",
	"设置保存失败":"Could not save settings", "外观保存失败":"Could not save appearance",
	"终端未连接":"Terminal disconnected", "正在定位…":"Opening tab…", "已定位":"Tab opened",
	"定位失败":"Could not open tab", "标签已切换，请打开 Orca":"Tab selected. Open Orca.", "会话已变更":"Session changed",
	"连接中…":"Connecting…", "已离线":"Offline", "暂无会话":"No sessions", "未连接":"Disconnected",
	"工作中":"Working", "等待":"Waiting", "中断":"Interrupted", "完成":"Done", "空闲":"Idle",
	"发型":"Hair", "眼睛":"Eyes", "表情":"Face", "配饰":"Extras", "侧分":"Side part", "短发":"Crop",
	"经典":"Classic", "中长发":"Mid & long", "造型":"Styled", "中分":"Curtains", "齐刘海":"Bangs", "波波头":"Bob",
	"长直发":"Long straight", "大波浪":"Waves", "高马尾":"Ponytail", "平头":"Flat top", "飞机头":"Quiff",
	"小卷发":"Curls", "蓬蓬卷":"Afro", "双卷髻":"Puffs", "双麻花辫":"Braids",
	"颜色":"Color", "发饰":"Hair clips", "小花":"Flower", "蝴蝶结":"Bow", "星星":"Star", "一字夹":"Barrettes", "串珠":"Beads",
	"包耳式":"Over-ear", "细梁贴耳":"Wire on-ear", "双梁监听":"Studio", "方形耳罩":"Square", "复古开放式":"Open-back",
	"口罩":"Masks", "布口罩":"Cloth", "立体口罩":"Contoured", "褶皱口罩":"Pleated", "呼吸阀":"Valve", "猫咪口罩":"Kitty",
	"斜刘海":"Side fringe", "蓬松":"Fluffy", "双丸子":"Twin buns", "高丸子":"High bun",
	"原版":"Classic", "圆眼":"Round", "豆豆眼":"Dots", "杏眼":"Almond", "星眸":"Stars", "笑眼":"Happy", "眯眯眼":"Squint",
	"不戴":"None", "圆框":"Round", "方框":"Square", "椭圆":"Oval", "猫眼":"Cat eye", "细框":"Thin",
	"眼镜":"Glasses", "小花发饰":"Flowers", "头戴耳机":"Headphones", "奶油白":"Cream", "柠檬黄":"Lemon",
	"樱花粉":"Blossom", "天空蓝":"Sky", "炭黑":"Charcoal", "米白":"Ivory", "珊瑚橙":"Coral",
	"湖蓝":"Lake", "薄荷绿":"Mint", "肤色":"Skin", "眉形":"Brows", "嘴型":"Mouth", "脸颊":"Cheeks", "素颜":"None",
	"‹  设置":"‹ Settings", "学生造型":"Appearance", "撤销":"Undo", "重做":"Redo", "左右拖动旋转":"Drag to rotate",
	"正面":"Front", "发色":"Color", "瞳色":"Iris", "原版眼睛":"Classic eyes", "大小":"Size", "间距":"Spacing",
	"角度":"Tilt", "镜框色":"Frame", "可与其他配饰同时佩戴":"Mix and match with other accessories",
	"随机造型":"Randomize", "恢复默认":"Reset", "只修改这位同学":"This student only", "保存造型":"Save look",
	"小课堂":"Class", "书架":"Books", "纸飞机":"Kite", "绘本":"Album", "手工课":"Craft", "植物园":"Bloom",
	"天文台":"Orbit", "音乐室":"Music", "实验室":"Lab", "演示":"Demo", "练习 %02d":"Task %02d",
	"正在给绘本的最后一页添加插画。":"Illustrating the last page.",
	"封面已经画好了。接下来选蓝色还是绿色？":"Cover ready. Blue or green?",
	"完成了新书架和阅读角。测试通过，尚未检查小屏幕。":"Tests passed. Small screens still need a check.",
	"整理好了今天的阅读清单。":"Today's reading list is ready.",
	"插画没有导出成功。请先检查画布尺寸。":"Export failed. Check the canvas size.",
}
