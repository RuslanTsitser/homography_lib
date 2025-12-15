# Homography Library

Кросс-платформенная библиотека для поиска якорного изображения на сцене и вычисления гомографии.

## Возможности

- Поиск изображения-якоря на другом изображении
- Вычисление матрицы гомографии 3x3
- Определение позиции (x, y), угла поворота и масштаба
- Поддержка iOS и Android
- Статическая линковка OpenCV (без внешних зависимостей)

## Структура проекта

```
homography_lib/
├── src/
│   ├── homography_api.h      # C API заголовок
│   └── homography_api.cpp    # Реализация
├── scripts/
│   ├── build_android.sh      # Сборка для Android
│   ├── build_ios.sh          # Сборка для iOS
│   ├── build_ios_fat.sh      # Сборка для iOS (всё в одном)
│   ├── build_opencv_android.sh
│   └── build_opencv_ios.sh
├── CMakeLists.txt
└── README.md
```

## Требования

### Общие

- CMake 3.16+
- OpenCV 4.x исходники (в `../opencv_src/opencv`)

### Android

- Android NDK (r21+)
- Переменная окружения `ANDROID_NDK` или `ANDROID_NDK_HOME`

### iOS

- Xcode 12+
- macOS

## Сборка

### Android

```bash
# Сделать скрипты исполняемыми
chmod +x scripts/*.sh

# Собрать (автоматически соберёт OpenCV если нужно)
./scripts/build_android.sh
```

Результат:

```
output/android/
├── arm64-v8a/libhomography.so
├── armeabi-v7a/libhomography.so
├── x86_64/libhomography.so
├── x86/libhomography.so
└── homography_api.h
```

### iOS

```bash
# Сборка с встроенным OpenCV (рекомендуется)
./scripts/build_ios_fat.sh
```

Результат:

```
output/ios/
├── homography.xcframework/
└── homography_api.h
```

## API

### Структура результата

```c
typedef struct {
    float center_x;       // X координата центра якоря на сцене
    float center_y;       // Y координата центра якоря на сцене
    float rotation;       // Угол поворота (радианы)
    float scale;          // Масштаб (1.0 = без изменений)
    double homography[9]; // Матрица гомографии 3x3
    float corners[8];     // 4 угла якоря на сцене [x0,y0,x1,y1,x2,y2,x3,y3]
    int num_matches;      // Количество найденных совпадений
    int status;           // 1=успех, 0=не найдено, <0=ошибка
} HomographyResult;
```

### Функции

```c
// Поиск по закодированным изображениям (JPEG/PNG)
HomographyResult find_homography(
    const uint8_t* anchor_bytes, size_t anchor_size,
    const uint8_t* scene_bytes, size_t scene_size
);

// Поиск по сырым пикселям (RGB/RGBA)
HomographyResult find_homography_raw(
    const uint8_t* anchor_data, int anchor_width, int anchor_height, int anchor_channels,
    const uint8_t* scene_data, int scene_width, int scene_height, int scene_channels
);

// Версия библиотеки
const char* homography_lib_version(void);
```

## Использование

### Dart/Flutter (FFI)

```dart
import 'dart:ffi';
import 'dart:typed_data';

// Загрузка библиотеки
final DynamicLibrary lib = Platform.isAndroid
    ? DynamicLibrary.open('libhomography.so')
    : DynamicLibrary.process();

// Определение структуры
final class HomographyResult extends Struct {
  @Float()
  external double centerX;
  @Float()
  external double centerY;
  @Float()
  external double rotation;
  @Float()
  external double scale;
  @Array(9)
  external Array<Double> homography;
  @Array(8)
  external Array<Float> corners;
  @Int32()
  external int numMatches;
  @Int32()
  external int status;
}

// Биндинг функции
typedef FindHomographyNative = HomographyResult Function(
  Pointer<Uint8> anchorBytes, IntPtr anchorSize,
  Pointer<Uint8> sceneBytes, IntPtr sceneSize,
);
typedef FindHomographyDart = HomographyResult Function(
  Pointer<Uint8> anchorBytes, int anchorSize,
  Pointer<Uint8> sceneBytes, int sceneSize,
);

final findHomography = lib
    .lookupFunction<FindHomographyNative, FindHomographyDart>('find_homography');

// Использование
HomographyResult detectAnchor(Uint8List anchorImage, Uint8List sceneImage) {
  final anchorPtr = malloc<Uint8>(anchorImage.length);
  final scenePtr = malloc<Uint8>(sceneImage.length);
  
  anchorPtr.asTypedList(anchorImage.length).setAll(0, anchorImage);
  scenePtr.asTypedList(sceneImage.length).setAll(0, sceneImage);
  
  final result = findHomography(
    anchorPtr, anchorImage.length,
    scenePtr, sceneImage.length,
  );
  
  malloc.free(anchorPtr);
  malloc.free(scenePtr);
  
  return result;
}
```

### Swift (iOS)

```swift
import Foundation

// Импорт заголовка через bridging header
// #import "homography_api.h"

func detectAnchor(anchorData: Data, sceneData: Data) -> HomographyResult {
    return anchorData.withUnsafeBytes { anchorPtr in
        sceneData.withUnsafeBytes { scenePtr in
            find_homography(
                anchorPtr.baseAddress?.assumingMemoryBound(to: UInt8.self),
                anchorData.count,
                scenePtr.baseAddress?.assumingMemoryBound(to: UInt8.self),
                sceneData.count
            )
        }
    }
}
```

### Kotlin (Android)

```kotlin
class HomographyLib {
    external fun findHomography(
        anchorBytes: ByteArray,
        sceneBytes: ByteArray
    ): HomographyResult
    
    companion object {
        init {
            System.loadLibrary("homography")
        }
    }
}

data class HomographyResult(
    val centerX: Float,
    val centerY: Float,
    val rotation: Float,
    val scale: Float,
    val homography: DoubleArray,
    val corners: FloatArray,
    val numMatches: Int,
    val status: Int
)
```

## Коды статуса

| Код | Значение |
|-----|----------|
| 1 | Успех, якорь найден |
| 0 | Якорь не найден (недостаточно совпадений) |
| -1 | Ошибка: неверные входные данные |
| -2 | Ошибка: не удалось декодировать изображение якоря |
| -3 | Ошибка: не удалось декодировать изображение сцены |

## Размер библиотеки

| Платформа | Размер |
|-----------|--------|
| Android arm64-v8a | ~8-12 MB |
| Android armeabi-v7a | ~6-10 MB |
| iOS arm64 | ~10-15 MB |

## Лицензия

MIT
