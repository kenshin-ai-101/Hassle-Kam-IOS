// 由参考项目 Edit.kt 逐句转换而来，函数名与原文件一致，便于对照。
import Foundation

struct Adjust: Equatable {
    var contrast: Int32
    var temp: Int32
    var tint: Int32
    var sat: Int32
    var sharp: Int32
    init(contrast: Int32 = 0, temp: Int32 = 0, tint: Int32 = 0, sat: Int32 = 0, sharp: Int32 = 0) {
        self.contrast = contrast
        self.temp = temp
        self.tint = tint
        self.sat = sat
        self.sharp = sharp
    }
    var isZero: Bool {
        return self == Adjust()
    }
}

