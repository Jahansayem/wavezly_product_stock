class Product {
    Product({
        this.id,
        this.name,
        this.cost,
        this.salePrice,
        this.wholesalePrice,
        this.group,
        this.location,
        this.company,
        this.quantity,
        this.image,
        this.description,
        this.barcode,
        this.expiryDate,
        this.stockAlertEnabled,
        this.minStockLevel,
        this.warrantyEnabled,
        this.warrantyDuration,
        this.warrantyUnit,
        this.serialNumber,
        this.sellOnline,
    });

    String? id;
    String? name;
    double? cost;
    double? salePrice;
    double? wholesalePrice;
    String? group;
    String? location;
    String? company;
    int? quantity;
    String? image;
    String? description;
    String? barcode;
    DateTime? expiryDate;
    bool? stockAlertEnabled;
    int? minStockLevel;
    /// Null means "not loaded/not edited": toMap then leaves the stored
    /// warranty and serial columns untouched.
    bool? warrantyEnabled;
    int? warrantyDuration;
    /// 'day' | 'month' | 'year'
    String? warrantyUnit;
    String? serialNumber;
    /// "অনলাইনে বিক্রি" flag. Null means "not loaded/not edited": toMap then
    /// leaves the stored sell_online column untouched.
    bool? sellOnline;

    bool get hasWarranty =>
        (warrantyEnabled ?? false) && (warrantyDuration ?? 0) > 0;

    factory Product.fromMap(Map<String, dynamic> json) => Product(
        id: json["id"] as String?,
        name: json["name"] as String?,
        cost: (json["cost"] as num?)?.toDouble(),
        salePrice: (json["sale_price"] as num?)?.toDouble(),
        wholesalePrice: (json["wholesale_price"] as num?)?.toDouble(),
        group: json["product_group"] as String?,
        location: json["location"] as String?,
        company: json["company"] as String?,
        quantity: _parseIntSafe(json["quantity"]),
        image: json["image_url"] as String?,
        description: json["description"] as String?,
        barcode: json["barcode"] as String?,
        expiryDate: json["expiry_date"] != null
            ? DateTime.parse(json["expiry_date"] as String)
            : null,
        stockAlertEnabled: _parseBoolSafe(json["stock_alert_enabled"]),
        minStockLevel: _parseIntSafe(json["min_stock_level"]),
        warrantyEnabled: _parseBoolSafe(json["warranty_enabled"]),
        warrantyDuration: _parseIntSafe(json["warranty_duration"]),
        warrantyUnit: json["warranty_unit"] as String?,
        serialNumber: json["serial_number"] as String?,
        sellOnline: _parseBoolSafe(json["sell_online"]),
    );

    static int? _parseIntSafe(dynamic value) {
        if (value == null) return null;
        if (value is int) return value;
        if (value is num) return value.toInt();
        if (value is String) return int.tryParse(value);
        return null;
    }

    static bool? _parseBoolSafe(dynamic value) {
        if (value == null) return null;
        if (value is bool) return value;
        if (value is int) return value != 0;
        if (value is String) {
            final lower = value.toLowerCase();
            if (lower == 'true' || lower == '1') return true;
            if (lower == 'false' || lower == '0') return false;
        }
        return null;
    }

    Map<String, dynamic> toMap() => {
        if (warrantyEnabled != null) ...{
            "warranty_enabled": warrantyEnabled! ? 1 : 0,
            "warranty_duration": warrantyEnabled! ? warrantyDuration : null,
            "warranty_unit": warrantyEnabled! ? warrantyUnit : null,
            "serial_number": serialNumber,
        },
        "name": name,
        "cost": cost,
        "sale_price": salePrice,
        "wholesale_price": wholesalePrice,
        "product_group": group,
        "location": location,
        "company": company,
        "quantity": quantity,
        "image_url": image,
        "description": description,
        "barcode": barcode,
        "expiry_date": expiryDate?.toIso8601String().split('T')[0],
        "stock_alert_enabled": stockAlertEnabled == null ? null : (stockAlertEnabled! ? 1 : 0),
        "min_stock_level": minStockLevel,
        if (sellOnline != null) "sell_online": sellOnline! ? 1 : 0,
    };
}
