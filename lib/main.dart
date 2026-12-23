
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:http/http.dart' as http;

const String imageKitPublicKey =
    'public_cgBXS1QaMJ46TyE9Rg3XYXp1KSc=';

const String uploadAuthUrl =
    'https://solitary-frog-033d.zyadalasmar22.workers.dev/auth';

const String imageKitUploadUrl =
    'https://upload.imagekit.io/api/v1/files/upload';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const HaywanApp());
}

class HaywanApp extends StatelessWidget {
  const HaywanApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'سوق الحيوان العراقي',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF167A50),
        ),
        scaffoldBackgroundColor: const Color(0xFFF8FAF8),
      ),
      home: const HomePage(),
    );
  }
}

class Animal {
  final String id;
  final String name;
  final String category;
  final String city;
  final String price;
  final String phone;
  final String emoji;
  final String description;
  final List<String> images;
  final String? video;

  Animal({
    required this.id,
    required this.name,
    required this.category,
    required this.city,
    required this.price,
    required this.phone,
    required this.emoji,
    required this.description,
    required this.images,
    this.video,
  });

  factory Animal.fromMap(
    String id,
    Map<String, dynamic> map,
  ) {
    return Animal(
      id: id,
      name: map['name']?.toString() ?? '',
      category: map['category']?.toString() ?? 'أخرى',
      city: map['city']?.toString() ?? 'بغداد',
      price: map['price']?.toString() ?? '0',
      phone: map['phone']?.toString() ?? '',
      emoji: map['emoji']?.toString() ?? '🐾',
      description: map['description']?.toString() ?? '',
      images: (map['images'] as List? ?? [])
          .map((e) => e.toString())
          .toList(),
      video: map['video']?.toString(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final ImagePicker picker = ImagePicker();

  final nameController = TextEditingController();
  final priceController = TextEditingController();
  final phoneController = TextEditingController();
  final descriptionController = TextEditingController();

  final categories = [
    'الكل',
    'طيور',
    'مواشي',
    'خيول',
    'حيوانات أليفة',
    'أسماك',
    'أخرى',
  ];

  final cities = [
    'بغداد',
    'نينوى',
    'البصرة',
    'أربيل',
    'ديالى',
    'الأنبار',
    'كركوك',
    'السليمانية',
    'دهوك',
    'النجف',
    'كربلاء',
    'بابل',
    'واسط',
    'القادسية',
    'ذي قار',
    'ميسان',
    'المثنى',
    'صلاح الدين',
  ];

  int page = 0;
  String selected = 'الكل';
  String search = '';
  String city = 'بغداد';
  String category = 'طيور';

  List<XFile> selectedImages = [];
  XFile? selectedVideo;

  bool publishing = false;

  final CollectionReference<Map<String, dynamic>> collection =
      FirebaseFirestore.instance.collection('animals');

  @override
  void dispose() {
    nameController.dispose();
    priceController.dispose();
    phoneController.dispose();
    descriptionController.dispose();
    super.dispose();
  }

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  String getEmoji(String value) {
    if (value == 'طيور') return '🐦';
    if (value == 'مواشي') return '🐑';
    if (value == 'خيول') return '🐎';
    if (value == 'حيوانات أليفة') return '🐈';
    if (value == 'أسماك') return '🐠';
    return '🐾';
  }

  // الحصول على بيانات الرفع المؤقتة من Cloudflare Worker
  Future<Map<String, dynamic>> getUploadAuth() async {
    final response = await http
        .get(Uri.parse(uploadAuthUrl))
        .timeout(const Duration(seconds: 30));

    if (response.statusCode != 200) {
      throw Exception('تعذر الحصول على تصريح رفع الملفات');
    }

    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  // رفع صورة أو فيديو إلى ImageKit
  Future<String> uploadMedia(XFile file) async {
    final auth = await getUploadAuth();

    final request = http.MultipartRequest(
      'POST',
      Uri.parse(imageKitUploadUrl),
    );

    request.fields.addAll({
      'publicKey': imageKitPublicKey,
      'token': auth['token'].toString(),
      'expire': auth['expire'].toString(),
      'signature': auth['signature'].toString(),
      'fileName':
          '${DateTime.now().microsecondsSinceEpoch}_${file.name}',
      'folder': '/haywan-market',
    });

    request.files.add(
      await http.MultipartFile.fromPath(
        'file',
        file.path,
      ),
    );

    final streamedResponse = await request.send().timeout(
      const Duration(minutes: 3),
    );

    final response = await http.Response.fromStream(
      streamedResponse,
    );

    if (response.statusCode != 200) {
      debugPrint('ImageKit error: ${response.body}');
      throw Exception('فشل رفع الملف');
    }

    final result =
        jsonDecode(response.body) as Map<String, dynamic>;

    final url = result['url']?.toString();

    if (url == null || url.isEmpty) {
      throw Exception('لم يتم استلام رابط الملف');
    }

    return url;
  }

  Future<void> pickImages() async {
    try {
      final images = await picker.pickMultiImage(
        imageQuality: 85,
      );

      if (images.isNotEmpty && mounted) {
        setState(() {
          final remaining = 10 - selectedImages.length;
          selectedImages.addAll(images.take(remaining));
        });

        if (images.length + selectedImages.length > 10) {
          showMessage('الحد الأعلى 10 صور');
        }
      }
    } catch (e) {
      showMessage('تعذر اختيار الصور');
    }
  }

  Future<void> takePhoto() async {
    try {
      final photo = await picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 85,
      );

      if (photo != null && mounted) {
        if (selectedImages.length >= 10) {
          showMessage('الحد الأعلى 10 صور');
          return;
        }

        setState(() => selectedImages.add(photo));
      }
    } catch (e) {
      showMessage('تعذر فتح الكاميرا');
    }
  }

  Future<void> recordVideo() async {
    try {
      final video = await picker.pickVideo(
        source: ImageSource.camera,
        maxDuration: const Duration(seconds: 60),
      );

      if (video != null && mounted) {
        setState(() => selectedVideo = video);
      }
    } catch (e) {
      showMessage('تعذر تسجيل الفيديو');
    }
  }

  Future<void> pickVideoGallery() async {
    try {
      final video = await picker.pickVideo(
        source: ImageSource.gallery,
      );

      if (video != null && mounted) {
        setState(() => selectedVideo = video);
      }
    } catch (e) {
      showMessage('تعذر اختيار الفيديو');
    }
  }

  Future<void> publishAnimal() async {
    if (publishing) return;

    if (nameController.text.trim().isEmpty ||
        priceController.text.trim().isEmpty ||
        phoneController.text.trim().isEmpty) {
      showMessage('يرجى إكمال المعلومات المطلوبة');
      return;
    }

    if (selectedImages.isEmpty) {
      showMessage('أضف صورة واحدة على الأقل للإعلان');
      return;
    }

    setState(() => publishing = true);

    try {
      showMessage('جاري رفع الصور...');

      final List<String> imageUrls = [];

      for (final image in selectedImages) {
        imageUrls.add(await uploadMedia(image));
      }

      String? videoUrl;

      if (selectedVideo != null) {
        showMessage('جاري رفع الفيديو...');
        videoUrl = await uploadMedia(selectedVideo!);
      }

      showMessage('جاري نشر الإعلان...');

      await collection.add({
        'name': nameController.text.trim(),
        'category': category,
        'city': city,
        'price': priceController.text.trim(),
        'phone': phoneController.text.trim(),
        'emoji': getEmoji(category),
        'description': descriptionController.text.trim(),
        'images': imageUrls,
        'video': videoUrl,
        'createdAt': FieldValue.serverTimestamp(),
      });

      nameController.clear();
      priceController.clear();
      phoneController.clear();
      descriptionController.clear();

      if (!mounted) return;

      setState(() {
        selectedImages.clear();
        selectedVideo = null;
        page = 0;
        publishing = false;
      });

      showMessage('تم نشر إعلانك بنجاح للجميع ❤️');
    } catch (e) {
      debugPrint('Publish error: $e');

      if (mounted) {
        setState(() => publishing = false);
        showMessage('تعذر نشر الإعلان. تحقق من الإنترنت وحاول مجدداً.');
      }
    }
  }

  Future<void> callSeller(String phone) async {
    final uri = Uri(scheme: 'tel', path: phone);

    if (!await launchUrl(uri)) {
      showMessage('تعذر فتح تطبيق الاتصال');
    }
  }

  Future<void> messageSeller(String phone) async {
    final uri = Uri(scheme: 'sms', path: phone);

    if (!await launchUrl(uri)) {
      showMessage('تعذر فتح تطبيق الرسائل');
    }
  }

  Future<void> openVideo(String video) async {
    final uri = Uri.tryParse(video);

    if (uri == null || !await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    )) {
      showMessage('تعذر تشغيل الفيديو');
    }
  }

  Widget networkImage(
    String url, {
    double? width,
    double? height,
    BoxFit fit = BoxFit.cover,
  }) {
    return Image.network(
      url,
      width: width,
      height: height,
      fit: fit,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;

        return const Center(
          child: CircularProgressIndicator(),
        );
      },
      errorBuilder: (_, __, ___) {
        return const Center(
          child: Icon(
            Icons.broken_image,
            size: 40,
            color: Colors.grey,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: const Color(0xFF167A50),
          foregroundColor: Colors.white,
          title: const Text(
            '🐾 سوق الحيوان العراقي',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
        body: page == 0
            ? homePage()
            : page == 1
                ? addPage()
                : accountPage(),
        bottomNavigationBar: NavigationBar(
          selectedIndex: page,
          onDestinationSelected: (value) {
            setState(() => page = value);
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home),
              label: 'الرئيسية',
            ),
            NavigationDestination(
              icon: Icon(Icons.add_circle),
              label: 'أضف إعلان',
            ),
            NavigationDestination(
              icon: Icon(Icons.person),
              label: 'حسابي',
            ),
          ],
        ),
      ),
    );
  }

  Widget homePage() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: collection.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text('حدث خطأ في تحميل الإعلانات'),
          );
        }

        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(),
          );
        }

        final animals = snapshot.data!.docs.map((doc) {
          return Animal.fromMap(doc.id, doc.data());
        }).toList();

        animals.sort((a, b) {
          final docs = snapshot.data!.docs;
          final aData = docs.firstWhere((d) => d.id == a.id).data();
          final bData = docs.firstWhere((d) => d.id == b.id).data();

          final aTime = aData['createdAt'] as Timestamp?;
          final bTime = bData['createdAt'] as Timestamp?;

          return (bTime?.millisecondsSinceEpoch ?? 0)
              .compareTo(aTime?.millisecondsSinceEpoch ?? 0);
        });

        final filtered = animals.where((a) {
          final matchesCategory =
              selected == 'الكل' || a.category == selected;

          final text = '${a.name} ${a.city} ${a.category}';

          return matchesCategory &&
              text.toLowerCase().contains(search.toLowerCase());
        }).toList();

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: const Color(0xFF167A50),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'أهلاً بك في سوق الحيوان',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'بيع وشراء الحيوانات والطيور في العراق',
                    style: TextStyle(color: Colors.white),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              decoration: const InputDecoration(
                hintText: 'ابحث عن حيوان أو طير...',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onChanged: (value) {
                setState(() => search = value);
              },
            ),
            const SizedBox(height: 15),
            const Text(
              'الأقسام',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 7,
              children: categories.map((c) {
                return ChoiceChip(
                  label: Text(c),
                  selected: selected == c,
                  onSelected: (_) {
                    setState(() => selected = c);
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
            const Text(
              'أحدث الإعلانات',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            if (filtered.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(25),
                  child: Text('لا توجد إعلانات حالياً'),
                ),
              ),
            ...filtered.map((a) {
              return Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  contentPadding: const EdgeInsets.all(12),
                  leading: a.images.isNotEmpty
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: networkImage(
                            a.images.first,
                            width: 65,
                            height: 65,
                          ),
                        )
                      : Text(
                          a.emoji,
                          style: const TextStyle(fontSize: 35),
                        ),
                  title: Text(
                    a.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Text('${a.category} • ${a.city}'),
                  trailing: Text(
                    '${a.price} د.ع',
                    style: const TextStyle(
                      color: Color(0xFF167A50),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  onTap: () => details(a),
                ),
              );
            }),
          ],
        );
      },
    );
  }

  Widget addPage() {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const Text(
          'إضافة إعلان جديد',
          style: TextStyle(
            fontSize: 23,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 18),
        TextField(
          controller: nameController,
          decoration: const InputDecoration(
            labelText: 'اسم الحيوان أو الطير',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: category,
          decoration: const InputDecoration(
            labelText: 'القسم',
            border: OutlineInputBorder(),
          ),
          items: categories.where((x) => x != 'الكل').map((x) {
            return DropdownMenuItem(
              value: x,
              child: Text(x),
            );
          }).toList(),
          onChanged: (v) {
            if (v != null) setState(() => category = v);
          },
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: city,
          decoration: const InputDecoration(
            labelText: 'المحافظة',
            border: OutlineInputBorder(),
          ),
          items: cities.map((x) {
            return DropdownMenuItem(
              value: x,
              child: Text(x),
            );
          }).toList(),
          onChanged: (v) {
            if (v != null) setState(() => city = v);
          },
        ),
        const SizedBox(height: 12),
        TextField(
          controller: priceController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'السعر بالدينار العراقي',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: phoneController,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'رقم الهاتف',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: descriptionController,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'وصف الحيوان وتفاصيله',
            hintText: 'اكتب العمر والحالة والمعلومات المهمة...',
            border: OutlineInputBorder(),
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 22),
        const Text(
          'صور الحيوان',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: publishing ? null : pickImages,
              icon: const Icon(Icons.photo_library),
              label: const Text('المعرض'),
            ),
            OutlinedButton.icon(
              onPressed: publishing ? null : takePhoto,
              icon: const Icon(Icons.camera_alt),
              label: const Text('الكاميرا'),
            ),
          ],
        ),
        if (selectedImages.isNotEmpty) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 105,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: selectedImages.asMap().entries.map((entry) {
                final index = entry.key;
                final image = entry.value;

                return Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.file(
                          File(image.path),
                          width: 100,
                          height: 100,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        top: 0,
                        right: 0,
                        child: IconButton(
                          onPressed: publishing
                              ? null
                              : () {
                                  setState(() {
                                    selectedImages.removeAt(index);
                                  });
                                },
                          icon: const Icon(
                            Icons.cancel,
                            color: Colors.red,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
        const SizedBox(height: 22),
        const Text(
          'فيديو الإعلان',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: publishing ? null : recordVideo,
              icon: const Icon(Icons.videocam),
              label: const Text('تسجيل فيديو'),
            ),
            OutlinedButton.icon(
              onPressed: publishing ? null : pickVideoGallery,
              icon: const Icon(Icons.video_library),
              label: const Text('اختيار فيديو'),
            ),
          ],
        ),
        if (selectedVideo != null)
          ListTile(
            leading: const Icon(Icons.video_file),
            title: Text(
              selectedVideo!.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: IconButton(
              onPressed: publishing
                  ? null
                  : () => setState(() => selectedVideo = null),
              icon: const Icon(Icons.delete, color: Colors.red),
            ),
          ),
        const SizedBox(height: 25),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: publishing ? null : publishAnimal,
            icon: publishing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.publish),
            label: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                publishing ? 'جاري النشر...' : 'نشر الإعلان',
                style: const TextStyle(fontSize: 17),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget accountPage() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.storefront,
            size: 75,
            color: Color(0xFF167A50),
          ),
          Text(
            'سوق الحيوان العراقي',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text('التصفح والنشر متاحان للجميع بدون حساب'),
        ],
      ),
    );
  }

  void details(Animal a) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            appBar: AppBar(
              title: const Text('تفاصيل الإعلان'),
            ),
            body: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (a.images.isNotEmpty)
                  SizedBox(
                    height: 230,
                    child: PageView(
                      children: a.images.map((image) {
                        return ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: networkImage(
                            image,
                            width: double.infinity,
                          ),
                        );
                      }).toList(),
                    ),
                  )
                else
                  Center(
                    child: Text(
                      a.emoji,
                      style: const TextStyle(fontSize: 90),
                    ),
                  ),
                const SizedBox(height: 15),
                Text(
                  a.name,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${a.price} دينار عراقي',
                  style: const TextStyle(
                    fontSize: 21,
                    color: Color(0xFF167A50),
                  ),
                ),
                const SizedBox(height: 8),
                Text('${a.category} • ${a.city}'),
                const SizedBox(height: 8),
                Text('رقم الهاتف: ${a.phone}'),
                const SizedBox(height: 12),
                const Text(
                  'وصف الإعلان',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  a.description.isEmpty
                      ? 'لا يوجد وصف'
                      : a.description,
                ),
                if (a.video != null && a.video!.isNotEmpty)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(
                      Icons.play_circle,
                      color: Color(0xFF167A50),
                    ),
                    title: const Text('مشاهدة فيديو الإعلان'),
                    onTap: () => openVideo(a.video!),
                  ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => callSeller(a.phone),
                    icon: const Icon(Icons.call),
                    label: const Text('اتصال بالبائع'),
                  ),
                ),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => messageSeller(a.phone),
                    icon: const Icon(Icons.message),
                    label: const Text('مراسلة البائع'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
