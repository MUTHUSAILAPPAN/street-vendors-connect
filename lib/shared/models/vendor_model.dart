class VendorModel {
	const VendorModel({
		required this.id,
		required this.ownerId,
		required this.name,
		required this.category,
		required this.description,
		required this.imageUrl,
		required this.rating,
		required this.followers,
		required this.isLive,
		required this.distanceKm,
		required this.latitude,
		required this.longitude,
		required this.isOpen,
	});

	final String id;
	final String ownerId;
	final String name;
	final String category;
	final String description;
	final String imageUrl;
	final double rating;
	final int followers;
	final bool isLive;
	final double distanceKm;
	final double latitude;
	final double longitude;
	final bool isOpen;

	factory VendorModel.fromMap(String id, Map<String, dynamic> data) {
		return VendorModel(
			id: id,
			ownerId: (data['ownerId'] as String?) ?? '',
			name: (data['name'] as String?) ?? '',
			category: (data['category'] as String?) ?? '',
			description: (data['description'] as String?) ?? '',
			imageUrl: (data['imageUrl'] as String?) ?? '',
			rating: (data['rating'] as num?)?.toDouble() ?? 0,
			followers: (data['followers'] as num?)?.toInt() ?? 0,
			isLive: (data['isLive'] as bool?) ?? false,
			distanceKm: (data['distanceKm'] as num?)?.toDouble() ?? 0,
			latitude: (data['latitude'] as num?)?.toDouble() ?? 0,
			longitude: (data['longitude'] as num?)?.toDouble() ?? 0,
			isOpen: (data['isOpen'] as bool?) ?? false,
		);
	}

	Map<String, dynamic> toMap() {
		return {
			'ownerId': ownerId,
			'name': name,
			'category': category,
			'description': description,
			'imageUrl': imageUrl,
			'rating': rating,
			'followers': followers,
			'isLive': isLive,
			'distanceKm': distanceKm,
			'latitude': latitude,
			'longitude': longitude,
			'isOpen': isOpen,
		};
	}

	VendorModel copyWith({
		String? id,
		String? ownerId,
		String? name,
		String? category,
		String? description,
		String? imageUrl,
		double? rating,
		int? followers,
		bool? isLive,
		double? distanceKm,
		double? latitude,
		double? longitude,
		bool? isOpen,
	}) {
		return VendorModel(
			id: id ?? this.id,
			ownerId: ownerId ?? this.ownerId,
			name: name ?? this.name,
			category: category ?? this.category,
			description: description ?? this.description,
			imageUrl: imageUrl ?? this.imageUrl,
			rating: rating ?? this.rating,
			followers: followers ?? this.followers,
			isLive: isLive ?? this.isLive,
			distanceKm: distanceKm ?? this.distanceKm,
			latitude: latitude ?? this.latitude,
			longitude: longitude ?? this.longitude,
			isOpen: isOpen ?? this.isOpen,
		);
	}
}
