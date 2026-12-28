import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/config/app_config.dart';
import '../data/products_repository.dart';

/// Small square photo for an order or cart line. Orders only carry the product
/// id, so the photo comes from the product list the app already loads.
class ProductThumb extends ConsumerWidget {
  const ProductThumb(this.productId, {super.key, this.size = 40});

  final int? productId;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final products = ref.watch(productsListProvider).value ?? const [];
    final url = productId == null
        ? ''
        : products.where((p) => p.id == productId).firstOrNull?.imageUrl ?? '';
    return ClipRRect(
      borderRadius: BorderRadius.circular(size / 5),
      child: SizedBox.square(
        dimension: size,
        child: ProductImage(url, cacheWidth: 160),
      ),
    );
  }
}

/// Litrato ng produkto. Dalawang anyo ang ibinibigay ng server: `data:` na
/// base64 (in-upload ng may-ari) at landas o link (hal. `/img/halimbawa/…`).
class ProductImage extends StatefulWidget {
  const ProductImage(this.url, {super.key, this.cacheWidth = 480});

  final String url;

  /// Lapad ng pag-decode, para hindi mabigat sa murang telepono.
  final int cacheWidth;

  @override
  State<ProductImage> createState() => _ProductImageState();
}

class _ProductImageState extends State<ProductImage> {
  ImageProvider? _image;

  @override
  void initState() {
    super.initState();
    _image = _basahin(widget.url);
  }

  @override
  void didUpdateWidget(ProductImage old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) _image = _basahin(widget.url);
  }

  static ImageProvider? _basahin(String raw) {
    final url = raw.trim();
    if (url.isEmpty) return null;
    try {
      if (url.startsWith('data:')) {
        final Uint8List bytes = UriData.parse(url).contentAsBytes();
        return bytes.isEmpty ? null : MemoryImage(bytes);
      }
      final uri = Uri.parse(AppConfig.apiBaseUrl).resolve(url);
      return uri.scheme == 'https' ? NetworkImage(uri.toString()) : null;
    } on FormatException {
      return null;
    }
  }

  // Icon na gamit na ng app: hindi nadadagdagan ng patch ang icon font.
  static const _wala = ColoredBox(
    color: Color(0xFFF1F5F9),
    child: Center(
      child: Icon(Icons.inventory_2_outlined, color: Color(0xFF94A3B8)),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final image = _image;
    if (image == null) return _wala;
    return Image(
      image: ResizeImage.resizeIfNeeded(widget.cacheWidth, null, image),
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      gaplessPlayback: true,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => _wala,
    );
  }
}
