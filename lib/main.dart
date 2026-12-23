
import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

void main() {
  runApp(const HaywanApp());
}

class HaywanApp extends StatelessWidget {
  const HaywanApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'سوق الحيوان',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF167A50),
        ),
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

  Animal(this.name, this.category, this.city,
      this.price, this.phone, this.emoji);
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int page = 0;
  String selected = 'الكل';
  String search = '';

  final nameController = TextEditingController();
  final priceController = TextEditingController();
  final phoneController = TextEditingController();

  final categories = [
    'الكل', 'طيور', 'مواشي', 'خيول',
    'حيوانات أليفة', 'أسماك', 'أخرى'
  ];

  final cities = [
    'بغداد', 'نينوى', 'البصرة', 'أربيل',
    'ديالى', 'الأنبار', 'كركوك', 'السليمانية',
    'دهوك', 'النجف', 'كربلاء', 'بابل',
    'واسط', 'القادسية', 'ذي قار', 'ميسان',
    'المثنى', 'صلاح الدين'
  ];

  String city = 'بغداد';
  String category = 'طيور';

  final List<Animal> animals = [
    Animal('زوج طيور بادجي', 'طيور', 'بغداد',
        '35000', '07700000001', '🐦'),
    Animal('ماعز بلدي', 'مواشي', 'ديالى',
        '180000', '07700000002', '🐐'),
    Animal('حصان عربي', 'خيول', 'نينوى',
        '2500000', '07700000003', '🐎'),
    Animal('قط منزلي', 'حيوانات أليفة', 'أربيل',
        '75000', '07700000004', '🐈'),
  ];

  @override
  void dispose() {
    nameController.dispose();
    priceController.dispose();
    phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = animals.where((a) {
      return (selected == 'الكل' || a.category == selected) &&
          ('${a.name} ${a.city}'.contains(search));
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
        body: page == 0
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
              icon: Icon(Icons.home), label: 'الرئيسية'),
            NavigationDestination(
              icon: Icon(Icons.add_circle), label: 'أضف إعلان'),
            NavigationDestination(
              icon: Icon(Icons.person), label: 'حسابي'),
          ],
        ),
      ),
    );
  }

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
        const Text('الأقسام',
            style: TextStyle(fontSize: 19,
                fontWeight: FontWeight.bold)),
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
        const Text('أحدث الإعلانات',
            style: TextStyle(fontSize: 19,
                fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        ...filtered.map((a) => Card(
          child: ListTile(
            contentPadding: const EdgeInsets.all(12),
            leading: Text(a.emoji,
                style: const TextStyle(fontSize: 35)),
            title: Text(a.name,
                style: const TextStyle(
                    fontWeight: FontWeight.bold)),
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
        )),
        const SizedBox(height: 15),
        const Text(
          'تنبيه: الإعلانات الحالية تجريبية وليست عروض بيع حقيقية.',
          style: TextStyle(color: Colors.grey, fontSize: 12),
        ),
      ],
    );
  }

  Widget addPage() {
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        const Text('إضافة إعلان جديد',
            style: TextStyle(fontSize: 23,
                fontWeight: FontWeight.bold)),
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
          items: categories.where((x) => x != 'الكل')
              .map((x) => DropdownMenuItem(
                value: x, child: Text(x))).toList(),
          onChanged: (v) => setState(() => category = v!),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: city,
          decoration: const InputDecoration(
            labelText: 'المحافظة',
            border: OutlineInputBorder(),
          ),
          items: cities.map((x) => DropdownMenuItem(
            value: x, child: Text(x))).toList(),
          onChanged: (v) => setState(() => city = v!),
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
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: () {
            if (nameController.text.isEmpty ||
                priceController.text.isEmpty ||
                phoneController.text.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('يرجى إكمال المعلومات'),
                ),
              );
              return;
            }

            setState(() {
              String emoji = category == 'طيور' ? '🐦' :
                  category == 'خيول' ? '🐎' :
                  category == 'مواشي' ? '🐑' : '🐾';

              animals.insert(0, Animal(
                nameController.text,
                category,
                city,
                priceController.text,
                phoneController.text,
                emoji,
              ));

              nameController.clear();
              priceController.clear();
              phoneController.clear();
              page = 0;
            });

            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('تمت إضافة الإعلان محلياً'),
              ),
            );
          },
          icon: const Icon(Icons.publish),
          label: const Text('نشر الإعلان'),
        ),
      ],
    );
  }

  Widget accountPage() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.person, size: 75,
              color: Color(0xFF167A50)),
          Text('حسابي',
              style: TextStyle(fontSize: 24,
                  fontWeight: FontWeight.bold)),
          Text('سيتم تفعيل الحسابات عند ربط قاعدة البيانات'),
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
            appBar: AppBar(title: const Text('تفاصيل الإعلان')),
            body: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(child: Text(a.emoji,
                      style: const TextStyle(fontSize: 90))),
                  Text(a.name,
                      style: const TextStyle(fontSize: 24,
                          fontWeight: FontWeight.bold)),
                  Text('${a.price} دينار عراقي',
                      style: const TextStyle(fontSize: 21,
                          color: Color(0xFF167A50))),
                  Text('${a.category} • ${a.city}'),
                  const Spacer(),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () async {
                        final uri = Uri(
                            scheme: 'tel', path: a.phone);
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(uri);
                        }
                      },
                      icon: const Icon(Icons.call),
                      label: const Text('اتصال بالبائع'),
                    ),
                  ),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        final uri = Uri(
                          scheme: 'sms',
                          path: a.phone,
                        );
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(uri);
                        }
                      },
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
