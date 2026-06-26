import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';
import 'package:ffi/ffi.dart';

// Struct C mapping
final class ExtractedFeatures extends Struct {
  external Pointer<Uint8> data;
  @Int32() external int size;
  @Int32() external int rows;
  @Int32() external int cols;
}

typedef ExtractFeaturesC = ExtractedFeatures Function(Pointer<Utf8>);
typedef ExtractFeaturesDart = ExtractedFeatures Function(Pointer<Utf8>);
typedef FreeFeaturesC = Void Function(ExtractedFeatures);
typedef FreeFeaturesDart = void Function(ExtractedFeatures);
typedef MatchFeaturesC = Float Function(Pointer<Uint8>, Int32, Int32, Pointer<Uint8>, Int32, Int32);
typedef MatchFeaturesDart = double Function(Pointer<Uint8>, int, int, Pointer<Uint8>, int, int);

class FingerprintData {
  final Uint8List data;
  final int rows;
  final int cols;

  FingerprintData(this.data, this.rows, this.cols);

  // Encode header metadata (rows & cols) dan blob SIFT
  Uint8List toBytes() {
    final builder = BytesBuilder();
    final header = ByteData(8);
    header.setInt32(0, rows, Endian.host);
    header.setInt32(4, cols, Endian.host);
    builder.add(header.buffer.asUint8List());
    builder.add(data);
    return builder.toBytes();
  }

  // Decode dari SQLite Blob
  static FingerprintData fromBytes(Uint8List bytes) {
    final header = ByteData.sublistView(bytes, 0, 8);
    final rows = header.getInt32(0, Endian.host);
    final cols = header.getInt32(4, Endian.host);
    final data = bytes.sublist(8);
    return FingerprintData(data, rows, cols);
  }
}

class FingerprintEngine {
  late DynamicLibrary _lib;
  late ExtractFeaturesDart _extractFeatures;
  late FreeFeaturesDart _freeFeatures;
  late MatchFeaturesDart _matchFeatures;

  FingerprintEngine() {
    _lib = Platform.isAndroid 
        ? DynamicLibrary.open("libnative_fingerprint.so") 
        : DynamicLibrary.process();
        
    _extractFeatures = _lib.lookupFunction<ExtractFeaturesC, ExtractFeaturesDart>('extract_fingerprint_features');
    _freeFeatures = _lib.lookupFunction<FreeFeaturesC, FreeFeaturesDart>('free_features');
    _matchFeatures = _lib.lookupFunction<MatchFeaturesC, MatchFeaturesDart>('match_features');
  }

  FingerprintData? extractFeatures(String imagePath) {
    final imagePathPtr = imagePath.toNativeUtf8();
    final result = _extractFeatures(imagePathPtr);
    malloc.free(imagePathPtr); // Hindari memory leak pointer string

    if (result.size == 0 || result.data == nullptr) {
      _freeFeatures(result);
      return null;
    }

    // Deep copy data dari C ke Dart Heap agar di-manage oleh Dart GC
    final dataList = result.data.asTypedList(result.size);
    final clonedList = Uint8List.fromList(dataList); 
    
    final rows = result.rows;
    final cols = result.cols;

    _freeFeatures(result); // Bebaskan memori milik C

    return FingerprintData(clonedList, rows, cols);
  }

  double matchFeatures(FingerprintData desc1, FingerprintData desc2) {
    final ptr1 = malloc.allocate<Uint8>(desc1.data.length);
    final ptr2 = malloc.allocate<Uint8>(desc2.data.length);

    ptr1.asTypedList(desc1.data.length).setAll(0, desc1.data);
    ptr2.asTypedList(desc2.data.length).setAll(0, desc2.data);

    final score = _matchFeatures(ptr1, desc1.rows, desc1.cols, ptr2, desc2.rows, desc2.cols);

    // Wajib di-free()
    malloc.free(ptr1);
    malloc.free(ptr2);

    return score;
  }
}
