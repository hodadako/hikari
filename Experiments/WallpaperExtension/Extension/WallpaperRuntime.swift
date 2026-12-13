// The WallpaperExtensionKit response layout is documented by Phosphene (MIT).
// See ../LICENSE-Phosphene.md for attribution and terms.
import Foundation
import CoreVideo
import IOSurface
import ImageIO
import ObjectiveC.runtime

enum PreviewError: LocalizedError {
    case incompatibleHost
    case invalidRequest
    case missingMovie

    var errorDescription: String? {
        switch self {
        case .incompatibleHost: "This version of the wallpaper host is incompatible with the preview."
        case .invalidRequest: "The wallpaper host sent a request the preview could not read."
        case .missingMovie: "The bundled preview movie or thumbnail is missing."
        }
    }
}

enum WallpaperRuntime {
    static let framework: UnsafeMutableRawPointer? = {
        guard [26, 27].contains(ProcessInfo.processInfo.operatingSystemVersion.majorVersion) else { return nil }
        let path = "/System/Library/PrivateFrameworks/WallpaperExtensionKit.framework/WallpaperExtensionKit"
        return dlopen(path, RTLD_LAZY | RTLD_LOCAL)
    }()

    static func contextResponse(id: UInt32) -> AnyObject? {
        response(className: "WallpaperRemoteContextXPC", ivarName: "box", value: id)
    }

    static func snapshotResponse(image: CGImage) -> AnyObject? {
        let properties: [IOSurfacePropertyKey: Any] = [
            .width: image.width, .height: image.height, .bytesPerElement: 4,
            .pixelFormat: kCVPixelFormatType_32BGRA
        ]
        guard let surface = IOSurface(properties: properties),
              surface.lock(options: [], seed: nil) == kIOReturnSuccess else { return nil }
        defer { surface.unlock(options: [], seed: nil) }
        guard let renderer = CGContext(
            data: surface.baseAddress, width: image.width, height: image.height,
            bitsPerComponent: 8, bytesPerRow: surface.bytesPerRow,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        ) else { return nil }
        renderer.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let reference = Unmanaged.passRetained(surface)
        if let result = response(className: "WallpaperSnapshotXPC", ivarName: "rawValue", value: reference.toOpaque()) {
            return result
        }
        reference.release()
        return nil
    }

    private static func response<Value>(className: String, ivarName: String, value: Value) -> AnyObject? {
        guard let responseClass = NSClassFromString(className),
              let ivar = class_getInstanceVariable(responseClass, ivarName) else { return nil }
        let offset = ivar_getOffset(ivar)
        let alignment = MemoryLayout<Value>.alignment
        // These host types wrap one value. Refuse layouts with other storage
        // or unexpected offsets so an OS update can't write into a new field.
        guard offset == MemoryLayout<UnsafeRawPointer>.size,
              offset.isMultiple(of: alignment),
              class_getInstanceSize(responseClass) == 2 * MemoryLayout<UnsafeRawPointer>.size,
              MemoryLayout<Value>.size <= MemoryLayout<UnsafeRawPointer>.size,
              let object = class_createInstance(responseClass, 0) as AnyObject? else { return nil }
        Unmanaged.passUnretained(object).toOpaque().storeBytes(of: value, toByteOffset: offset, as: Value.self)
        return object
    }

    static func property(_ name: String, in object: Any?, depth: Int = 0) -> Any? {
        guard let object, depth < 4 else { return nil }
        let children = Mirror(reflecting: object).children
        if let value = children.first(where: { $0.label == name })?.value { return value }
        for child in children {
            if let value = property(name, in: child.value, depth: depth + 1) { return value }
        }
        return nil
    }

    static func surfaceID(_ object: Any?) -> UUID? {
        property("id", in: object) as? UUID
    }

    static func thumbnail(at url: URL) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: 1280
        ] as CFDictionary)
    }
}
