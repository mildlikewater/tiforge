/// 通用间距（4 的倍数，与设计 tokens 配套使用）。
const double kSpace2 = 2;
const double kSpace4 = 4;
const double kSpace6 = 6;
const double kSpace8 = 8;
const double kSpace10 = 10;
const double kSpace12 = 12;
const double kSpace14 = 14;
const double kSpace16 = 16;
const double kSpace20 = 20;
const double kSpace24 = 24;
const double kSpace32 = 32;

/// 数字输入框通用输入范围（仅用于保证数值为正，不限制实际使用范围）。
const double kMinInputValue = 0.01;
const double kMaxInputValue = 1e8;

/// 底部悬浮胶囊导航的净空（不含系统底部安全区，调用方需叠加
/// MediaQuery.viewPadding.bottom）：内容滚动到底部时与屏幕底边的距离，
/// 避免最后一个可操作元素被悬浮胶囊遮挡。
const double kFloatingNavClearance = 82;
