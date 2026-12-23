
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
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
  String name;
  String category;
  String city;
  String price;
  String phone;
  String emoji;
  String description;
  List<String> images;
  String? video;

  Animal({
    required this.name,
    required this.category,
    required this.city,
    required this.price,
    required this.phone,
    required this.emoji,
    this.description = '',
    this.images = const [],
    this.video,
  });

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'category': category,
      'city': city,
      'price': price,
      'phone': phone,
      'emoji': emoji,
      'description': description,
      'images': images,
      'video': video,
    };
  }

  factory Animal.fromMap(Map<String, dynamic> map) {
    return Animal(
      name: map['name'] ?? '',
      category: map['category'] ?? 'أخرى',
      city: map['city'] ?? 'بغداد',
      price: map['price'] ?? '0',
      phone: map['phone'] ?? '',
      emoji: map['emoji'] ?? '🐾',
      description: map['description'] ?? '',
      images: List<String>.from(map['images'] ?? []),
      video: map['video'],
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int page = 0;

  final ImagePicker picker = ImagePicker();

  List<XFile> selectedImages = [];
  XFile? selectedVideo;

  bool loading = true;

  String selected = 'الكل';
  String search = '';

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

  String city = 'بغداد';
  String category = 'طيور';

  List<Animal> animals = [];

  @override
  void initState() {
    super.initState();
    loadAnimals();
  }

  @override
  void dispose() {
    nameController.dispose();
    priceController.dispose();
    phoneController.dispose();
    descriptionController.dispose();
    super.dispose();
  }

  // الإعلانات التجريبية
  List<Animal> demoAnimals() {
    return [
      Animal(
        name: 'زوج طيور بادجي',
        category: 'طيور',
        city: 'بغداد',
        price: '35000',
        phone: '07700000001',
        emoji: '🐦',
        description: 'زوج طيور بادجي.',
      ),
      Animal(
        name: 'ماعز بلدي',
        category: 'مواشي',
        city: 'ديالى',
        price: '180000',
        phone: '07700000002',
        emoji: '🐐',
        description: 'ماعز بلدي.',
      ),
      Animal(
        name: 'حصان عربي',
        category: 'خيول',
        city: 'نينوى',
        price: '2500000',
        phone: '07700000003',
        emoji: '🐎',
        description: 'حصان عربي.',
      ),
      Animal(
        name: 'قط منزلي',
        category: 'حيوانات أليفة',
        city: 'أربيل',
        price: '75000',
        phone: '07700000004',
        emoji: '🐈',
        description: 'قط منزلي.',
      ),
    ];
  }

  // حفظ الإعلانات في الهاتف
  Future<void> saveAnimals() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final data = animals.map((a) => a.toMap()).toList();

      await prefs.setString('animals_data', jsonEncode(data));
    } catch (e) {
      debugPrint('Save error: $e');
    }
  }

  // استرجاع الإعلانات عند فتح التطبيق
  Future<void> loadAnimals() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final saved = prefs.getString('animals_data');

      if (saved != null) {
        final List decoded = jsonDecode(saved);

        animals = decoded.map((item) {
          return Animal.fromMap(
            Map<String, dynamic>.from(item),
          );
        }).toList();
      } else {
        animals = demoAnimals();
        await saveAnimals();
      }
    } catch (e) {
      debugPrint('Load error: $e');
      animals = demoAnimals();
    }

    if (mounted) {
      setState(() {
        loading = false;
      });
    }
  }

  // نسخ الصور والفيديو إلى مجلد دائم
  Future<String> saveMedia(XFile file) async {
    final appDirectory = await getApplicationDocumentsDirectory();

    final mediaDirectory = Directory(
      '${appDirectory.path}/animal_media',
    );

    if (!await mediaDirectory.exists()) {
      await mediaDirectory.create(recursive: true);
    }

    final extension = file.path.contains('.')
        ? file.path.split('.').last
        : 'jpg';

    final fileName =
        '${DateTime.now().microsecondsSinceEpoch}.$extension';

    final destination = '${mediaDirectory.path}/$fileName';

    await File(file.path).copy(destination);

    return destination;
  }

  Future<void> pickImages() async {
    try {
      final images = await picker.pickMultiImage(
        imageQuality: 85,
      );

      if (images.isNotEmpty && mounted) {
        setState(() {
          selectedImages.addAll(images);
        });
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
        setState(() {
          selectedImages.add(photo);
        });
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
        setState(() {
          selectedVideo = video;
        });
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
        setState(() {
          selectedVideo = video;
        });
      }
    } catch (e) {
      showMessage('تعذر اختيار الفيديو');
    }
  }

  String getEmoji(String value) {
    if (value == 'طيور') return '🐦';
    if (value == 'مواشي') return '🐑';
    if (value == 'خيول') return '🐎';
    if (value == 'حيوانات أليفة') return '🐈';
    if (value == 'أسماك') return '🐠';
    return '🐾';
  }

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // نشر الإعلان وحفظ الوسائط
  Future<void> publishAnimal() async {
    if (nameController.text.trim().isEmpty ||
        priceController.text.trim().isEmpty ||
        phoneController.text.trim().isEmpty) {
      showMessage('يرجى إكمال المعلومات المطلوبة');
      return;
    }

    if (loading) return;

    showMessage('جاري حفظ الإعلان...');

    try {
      final List<String> savedImages = [];

      for (final image in selectedImages) {
        savedImages.add(await saveMedia(image));
      }

      String? savedVideo;

      if (selectedVideo != null) {
        savedVideo = await saveMedia(selectedVideo!);
      }

      final animal = Animal(
        name: nameController.text.trim(),
        category: category,
        city: city,
        price: priceController.text.trim(),
        phone: phoneController.text.trim(),
        emoji: getEmoji(category),
        description: descriptionController.text.trim(),
        images: savedImages,
        video: savedVideo,
      );

      setState(() {
        animals.insert(0, animal);

        nameController.clear();
        priceController.clear();
        phoneController.clear();
        descriptionController.clear();

        selectedImages = [];
        selectedVideo = null;

        page = 0;
      });

      await saveAnimals();

      showMessage('تم نشر الإعلان وحفظه على الهاتف بنجاح');
    } catch (e) {
      showMessage('حدث خطأ أثناء حفظ الإعلان');
      debugPrint('Publish error: $e');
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

  @override
  Widget build(BuildContext context) {
    final filtered = animals.where((a) {
      final matchesCategory =
          selected == 'الكل' || a.category == selected;

      final matchesSearch =
          '${a.name} ${a.city} ${a.category}'
              .toLowerCase()
              .contains(search.toLowerCase());

      return matchesCategory && matchesSearch;
    }).toList();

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
        body: loading
            ? const Center(
                child: CircularProgressIndicator(),
              )
            : page == 0
                ? homePage(filtered)
                : page == 1
                    ? addPage()
                    : accountPage(),
        bottomNavigationBar: NavigationBar(
          selectedIndex: page,
          onDestinationSelected: (v) {
            setState(() => page = v);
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

  // الصفحة الرئيسية
  Widget homePage(List<Animal> filtered) {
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
          onChanged: (v) => setState(() => search = v),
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
              child: Text('لا توجد إعلانات'),
            ),
          ),
        ...filtered.map((a) {
          final hasImage = a.images.isNotEmpty &&
              File(a.images.first).existsSync();

          return Card(
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              contentPadding: const EdgeInsets.all(12),
              leading: hasImage
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.file(
                        File(a.images.first),
                        width: 65,
                        height: 65,
                        fit: BoxFit.cover,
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
        const SizedBox(height: 15),
        const Text(
          'تنبيه: الإعلانات الحالية تجريبية وليست عروض بيع حقيقية.',
          style: TextStyle(
            color: Colors.grey,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  // صفحة إضافة الإعلان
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
            if (v != null) {
              setState(() => category = v);
            }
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
            if (v != null) {
              setState(() => city = v);
            }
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
              onPressed: pickImages,
              icon: const Icon(Icons.photo_library),
              label: const Text('المعرض'),
            ),
            OutlinedButton.icon(
              onPressed: takePhoto,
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
                          onPressed: () {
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
              onPressed: recordVideo,
              icon: const Icon(Icons.videocam),
              label: const Text('تسجيل فيديو'),
            ),
            OutlinedButton.icon(
              onPressed: pickVideoGallery,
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
              onPressed: () {
                setState(() {
                  selectedVideo = null;
                });
              },
              icon: const Icon(
                Icons.delete,
                color: Colors.red,
              ),
            ),
          ),
        const SizedBox(height: 25),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: publishAnimal,
            icon: const Icon(Icons.publish),
            label: const Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'نشر الإعلان',
                style: TextStyle(fontSize: 17),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // صفحة الحساب
  Widget accountPage() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.person,
            size: 75,
            color: Color(0xFF167A50),
          ),
          Text(
            'حسابي',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            'سيتم تفعيل الحسابات عند ربط قاعدة البيانات',
          ),
        ],
      ),
    );
  }

  // تفاصيل الإعلان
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
            body: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (a.images.isNotEmpty)
                    SizedBox(
                      height: 220,
                      child: PageView(
                        children: a.images.map((image) {
                          final file = File(image);

                          if (!file.existsSync()) {
                            return const Center(
                              child: Icon(
                                Icons.image_not_supported,
                                size: 50,
                              ),
                            );
                          }

                          return ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.file(
                              file,
                              fit: BoxFit.cover,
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
                  if (a.video != null)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.video_file,
                        color: Color(0xFF167A50),
                      ),
                      title: const Text('يوجد فيديو مرفق بالإعلان'),
                      subtitle: Text(
                        a.video!.split('/').last,
                      ),
                    ),
                  const Spacer(),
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
      ),
    );
  }
}
