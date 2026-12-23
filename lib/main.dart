import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const String imageKitPublicKey = 'public_cgBXS1QaMJ46TyE9Rg3XYXp1KSc=';
const String uploadAuthUrl = 'https://solitary-frog-033d.zyadalasmar22.workers.dev/auth';
const String imageKitUploadUrl = 'https://upload.imagekit.io/api/v1/files/upload';
const Color green = Color(0xFF167A50);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const HaywanApp());
}

class HaywanApp extends StatelessWidget {
  const HaywanApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'سوق الحيوان العراقي',
    theme: ThemeData(useMaterial3: true, colorScheme: ColorScheme.fromSeed(seedColor: green), scaffoldBackgroundColor: const Color(0xFFF7F9F7), appBarTheme: const AppBarTheme(backgroundColor: green, foregroundColor: Colors.white)),
    home: const HomePage(),
  );
}

class Animal {
  final String id, name, category, city, price, phone, emoji, description;
  final List<String> images;
  final String? video;
  final DateTime? createdAt;
  Animal({required this.id, required this.name, required this.category, required this.city, required this.price, required this.phone, required this.emoji, required this.description, required this.images, this.video, this.createdAt});
  factory Animal.fromDoc(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
    final m = doc.data();
    final raw = m['createdAt'];
    return Animal(id: doc.id, name: '${m['name'] ?? ''}', category: '${m['category'] ?? 'أخرى'}', city: '${m['city'] ?? ''}', price: '${m['price'] ?? '0'}', phone: '${m['phone'] ?? ''}', emoji: '${m['emoji'] ?? '🐾'}', description: '${m['description'] ?? ''}', images: (m['images'] as List? ?? []).map((e) => '$e').toList(), video: m['video']?.toString(), createdAt: raw is Timestamp ? raw.toDate() : null);
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final picker = ImagePicker();
  final nameController = TextEditingController(), priceController = TextEditingController(), phoneController = TextEditingController(), descriptionController = TextEditingController();
  final collection = FirebaseFirestore.instance.collection('animals');
  final categories = const ['الكل','طيور','مواشي','خيول','حيوانات أليفة','أسماك','أخرى'];
  final cities = const ['بغداد','نينوى','البصرة','أربيل','ديالى','الأنبار','كركوك','السليمانية','دهوك','النجف','كربلاء','بابل','واسط','القادسية','ذي قار','ميسان','المثنى','صلاح الدين'];
  int page = 0;
  String selectedCategory = 'الكل', selectedCity = 'الكل', search = '', category = 'طيور', city = 'بغداد', sort = 'الأحدث';
  final Set<String> favorites = {};
  List<XFile> selectedImages = [];
  XFile? selectedVideo;
  bool publishing = false;

  @override
  void initState() { super.initState(); _loadFavorites(); }
  Future<void> _loadFavorites() async { final p = await SharedPreferences.getInstance(); if (!mounted) return; setState(() => favorites.addAll(p.getStringList('haywan_favorites') ?? [])); }
  Future<void> _saveFavorites() async { final p = await SharedPreferences.getInstance(); await p.setStringList('haywan_favorites', favorites.toList()); }
  @override
  void dispose() { nameController.dispose(); priceController.dispose(); phoneController.dispose(); descriptionController.dispose(); super.dispose(); }
  void msg(String s) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s))); }
  String emoji(String c) => {'طيور':'🐦','مواشي':'🐑','خيول':'🐎','حيوانات أليفة':'🐈','أسماك':'🐠'}[c] ?? '🐾';
  String digits(String s) { const ar='٠١٢٣٤٥٦٧٨٩'; const fa='۰۱۲۳۴۵۶۷۸۹'; var out=s.trim(); for (var i=0;i<10;i++){out=out.replaceAll(ar[i], '$i').replaceAll(fa[i], '$i');} return out; }
  int priceValue(String s) => int.tryParse(digits(s).replaceAll(',', '').replaceAll('٬','').replaceAll(' ','')) ?? 0;

  Future<Map<String,dynamic>> getUploadAuth() async {
    final r = await http.get(Uri.parse(uploadAuthUrl)).timeout(const Duration(seconds:30));
    if (r.statusCode != 200) throw Exception('تعذر الحصول على تصريح الرفع');
    return jsonDecode(r.body) as Map<String,dynamic>;
  }
  Future<String> uploadMedia(XFile file) async {
    final auth = await getUploadAuth();
    final req = http.MultipartRequest('POST', Uri.parse(imageKitUploadUrl));
    req.fields.addAll({'publicKey':imageKitPublicKey,'token':'${auth['token']}','expire':'${auth['expire']}','signature':'${auth['signature']}','fileName':'${DateTime.now().microsecondsSinceEpoch}_${file.name}','folder':'/haywan-market'});
    req.files.add(await http.MultipartFile.fromPath('file', file.path));
    final streamed = await req.send().timeout(const Duration(minutes:3));
    final res = await http.Response.fromStream(streamed);
    if (res.statusCode != 200) { debugPrint('ImageKit: ${res.body}'); throw Exception('فشل رفع الملف'); }
    final url = (jsonDecode(res.body) as Map<String,dynamic>)['url']?.toString();
    if (url == null || url.isEmpty) throw Exception('رابط الملف غير موجود');
    return url;
  }
  Future<void> pickImages() async {
    try { final files = await picker.pickMultiImage(imageQuality:85); if (files.isEmpty || !mounted) return; final remaining = 10-selectedImages.length; setState(() => selectedImages.addAll(files.take(remaining))); if (files.length > remaining) msg('يسمح بحد أقصى 10 صور للإعلان'); }
    catch (_) { msg('تعذر اختيار الصور'); }
  }
  Future<void> takePhoto() async {
    try { if (selectedImages.length >= 10) { msg('الحد الأعلى 10 صور'); return; } final f=await picker.pickImage(source:ImageSource.camera,imageQuality:85); if(f!=null&&mounted)setState(()=>selectedImages.add(f)); }
    catch (_) { msg('تعذر فتح الكاميرا'); }
  }
  Future<void> chooseVideo(bool camera) async {
    try { final f=await picker.pickVideo(source:camera?ImageSource.camera:ImageSource.gallery,maxDuration:camera?const Duration(seconds:60):null); if(f!=null&&mounted)setState(()=>selectedVideo=f); }
    catch (_) { msg('تعذر اختيار الفيديو'); }
  }
  Future<void> publishAnimal() async {
    if(publishing)return;
    if(nameController.text.trim().isEmpty||priceController.text.trim().isEmpty||phoneController.text.trim().isEmpty){msg('يرجى إكمال الاسم والسعر ورقم الهاتف');return;}
    if(priceValue(priceController.text)<0){msg('السعر غير صحيح');return;}
    if(selectedImages.isEmpty){msg('أضف صورة واحدة على الأقل');return;}
    setState(()=>publishing=true);
    try {
      msg('جاري رفع الصور...'); final urls=<String>[];
      for(final f in selectedImages){urls.add(await uploadMedia(f));}
      String? videoUrl; if(selectedVideo!=null){msg('جاري رفع الفيديو...');videoUrl=await uploadMedia(selectedVideo!);}
      await collection.add({'name':nameController.text.trim(),'category':category,'city':city,'price':digits(priceController.text.trim()),'phone':digits(phoneController.text.trim()),'emoji':emoji(category),'description':descriptionController.text.trim(),'images':urls,'video':videoUrl,'createdAt':FieldValue.serverTimestamp()});
      nameController.clear();priceController.clear();phoneController.clear();descriptionController.clear();
      if(!mounted)return; setState(() { selectedImages.clear(); selectedVideo=null; publishing=false; page=0; }); msg('تم نشر إعلانك بنجاح ❤️');
    } catch(e){debugPrint('Publish error: $e');if(mounted){setState(()=>publishing=false);msg('تعذر النشر. تحقق من الإنترنت وحاول مجدداً.');}}
  }
  Future<void> toggleFavorite(Animal a) async { setState(()=>favorites.contains(a.id)?favorites.remove(a.id):favorites.add(a.id)); await _saveFavorites(); }
  Future<void> callSeller(String phone) async { final u=Uri(scheme:'tel',path:phone); if(!await launchUrl(u))msg('تعذر فتح الاتصال'); }
  Future<void> whatsappSeller(String phone, String animal) async {
    var n=digits(phone).replaceAll(RegExp(r'[^0-9]'), '');
    if(n.startsWith('00'))n=n.substring(2); if(n.startsWith('0'))n='964${n.substring(1)}';
    if(!n.startsWith('964') && n.length==10)n='964$n';
    final u=Uri.https('wa.me','/$n',{'text':'السلام عليكم، مهتم بإعلان $animal في سوق الحيوان العراقي.'});
    if(!await launchUrl(u,mode:LaunchMode.externalApplication))msg('تعذر فتح واتساب');
  }
  Future<void> openVideo(String link) async { final u=Uri.tryParse(link); if(u==null||!await launchUrl(u,mode:LaunchMode.externalApplication))msg('تعذر فتح الفيديو'); }
  Future<void> reportAnimal(Animal a) async {
    const reasons=['إعلان وهمي أو مضلل','سعر أو معلومات غير صحيحة','محتوى غير مناسب','حيوان مريض أو إساءة للحيوان','سبب آخر'];
    String reason=reasons.first;
    final picked=await showDialog<String>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setD)=>AlertDialog(title:const Text('الإبلاغ عن الإعلان'),content:DropdownButtonFormField<String>(value:reason,items:reasons.map((r)=>DropdownMenuItem(value:r,child:Text(r))).toList(),onChanged:(v){if(v!=null)setD(()=>reason=v);}),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('إلغاء')),FilledButton(onPressed:()=>Navigator.pop(ctx,reason),child:const Text('إرسال'))])));
    if(picked==null)return;
    try { await FirebaseFirestore.instance.collection('reports').add({'animalId':a.id,'reason':picked,'createdAt':FieldValue.serverTimestamp()}); msg('تم إرسال البلاغ، شكراً لمساعدتنا'); }
    catch(_){msg('تعذر إرسال البلاغ حالياً');}
  }
  Widget netImage(String url,{double? width,double? height})=>Image.network(url,width:width,height:height,fit:BoxFit.cover,loadingBuilder:(c,w,p)=>p==null?w:const Center(child:CircularProgressIndicator()),errorBuilder:(_,__,___)=>const Center(child:Icon(Icons.broken_image,color:Colors.grey,size:38)));

  @override
  Widget build(BuildContext context)=>Directionality(textDirection:TextDirection.rtl,child:Scaffold(
    appBar:AppBar(title:const Text('🐾 سوق الحيوان العراقي',style:TextStyle(fontWeight:FontWeight.bold)),actions:[if(page==0)IconButton(tooltip:'المفضلة',onPressed:()=>setState(()=>page=1),icon:const Icon(Icons.favorite))]),
    body: page==0?homePage():page==1?favoritesPage():page==2?addPage():accountPage(),
    bottomNavigationBar:NavigationBar(selectedIndex:page,onDestinationSelected:(v)=>setState(()=>page=v),destinations:const [NavigationDestination(icon:Icon(Icons.home_outlined),selectedIcon:Icon(Icons.home),label:'الرئيسية'),NavigationDestination(icon:Icon(Icons.favorite_border),selectedIcon:Icon(Icons.favorite),label:'المفضلة'),NavigationDestination(icon:Icon(Icons.add_circle_outline),selectedIcon:Icon(Icons.add_circle),label:'أضف إعلان'),NavigationDestination(icon:Icon(Icons.person_outline),label:'حسابي')]),
  ));

  Widget banner()=>Container(padding:const EdgeInsets.all(22),decoration:BoxDecoration(color:green,borderRadius:BorderRadius.circular(18)),child:const Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('أهلاً بك في سوق الحيوان',style:TextStyle(color:Colors.white,fontSize:22,fontWeight:FontWeight.bold)),SizedBox(height:7),Text('بيع وشراء الحيوانات والطيور في جميع أنحاء العراق',style:TextStyle(color:Colors.white))]));
  List<Animal> filterAnimals(List<Animal> all,{bool onlyFavorites=false}) {
    final q=search.trim().toLowerCase(); final list=all.where((a){final fav=!onlyFavorites||favorites.contains(a.id);final cat=selectedCategory=='الكل'||a.category==selectedCategory;final c=selectedCity=='الكل'||a.city==selectedCity;final txt='${a.name} ${a.city} ${a.category} ${a.description}'.toLowerCase();return fav&&cat&&c&&txt.contains(q);}).toList();
    if(sort=='الأقل سعراً')list.sort((a,b)=>priceValue(a.price).compareTo(priceValue(b.price)));
    else if(sort=='الأعلى سعراً')list.sort((a,b)=>priceValue(b.price).compareTo(priceValue(a.price)));
    else list.sort((a,b)=>(b.createdAt?.millisecondsSinceEpoch??0).compareTo(a.createdAt?.millisecondsSinceEpoch??0));
    return list;
  }
  Widget filters()=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[TextField(decoration:const InputDecoration(hintText:'ابحث عن حيوان أو محافظة...',prefixIcon:Icon(Icons.search),border:OutlineInputBorder()),onChanged:(v)=>setState(()=>search=v)),const SizedBox(height:10),Wrap(spacing:7,runSpacing:5,children:categories.map((c)=>ChoiceChip(label:Text(c),selected:selectedCategory==c,onSelected:(_)=>setState(()=>selectedCategory=c))).toList()),const SizedBox(height:8),Row(children:[Expanded(child:DropdownButtonFormField<String>(value:selectedCity,decoration:const InputDecoration(labelText:'المحافظة',border:OutlineInputBorder(),isDense:true),items:['الكل',...cities].map((c)=>DropdownMenuItem(value:c,child:Text(c))).toList(),onChanged:(v)=>setState(()=>selectedCity=v??'الكل'))),const SizedBox(width:8),Expanded(child:DropdownButtonFormField<String>(value:sort,decoration:const InputDecoration(labelText:'الترتيب',border:OutlineInputBorder(),isDense:true),items:['الأحدث','الأقل سعراً','الأعلى سعراً'].map((s)=>DropdownMenuItem(value:s,child:Text(s))).toList(),onChanged:(v)=>setState(()=>sort=v??'الأحدث')))])]);
  Widget homePage()=>StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:collection.snapshots(),builder:(context,s){if(s.hasError)return const Center(child:Text('حدث خطأ في تحميل الإعلانات'));if(!s.hasData)return const Center(child:CircularProgressIndicator());final all=s.data!.docs.map(Animal.fromDoc).toList();final list=filterAnimals(all);return ListView(padding:const EdgeInsets.all(15),children:[banner(),const SizedBox(height:15),filters(),const SizedBox(height:18),Text('الإعلانات (${list.length})',style:const TextStyle(fontSize:19,fontWeight:FontWeight.bold)),const SizedBox(height:8),if(list.isEmpty)const Padding(padding:EdgeInsets.all(30),child:Center(child:Text('لا توجد إعلانات مطابقة حالياً'))),...list.map(animalCard)]);});
  Widget favoritesPage()=>StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream:collection.snapshots(),builder:(context,s){if(!s.hasData)return const Center(child:CircularProgressIndicator());final all=s.data!.docs.map(Animal.fromDoc).toList();final list=filterAnimals(all,onlyFavorites:true);return ListView(padding:const EdgeInsets.all(15),children:[const Text('إعلاناتي المفضلة',style:TextStyle(fontSize:22,fontWeight:FontWeight.bold)),const SizedBox(height:12),if(list.isEmpty)const Padding(padding:EdgeInsets.all(30),child:Center(child:Text('لم تضف أي إعلان للمفضلة بعد'))),...list.map(animalCard)]);});
  Widget animalCard(Animal a)=>Card(clipBehavior:Clip.antiAlias,child:InkWell(onTap:()=>details(a),child:Padding(padding:const EdgeInsets.all(10),child:Row(children:[ClipRRect(borderRadius:BorderRadius.circular(10),child:a.images.isNotEmpty?netImage(a.images.first,width:92,height:92):Container(width:92,height:92,color:Colors.black12,child:Center(child:Text(a.emoji,style:const TextStyle(fontSize:38))))),const SizedBox(width:12),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(a.name,style:const TextStyle(fontWeight:FontWeight.bold,fontSize:16),maxLines:1,overflow:TextOverflow.ellipsis),Text('${a.category} • ${a.city}',style:const TextStyle(color:Colors.black54)),const SizedBox(height:5),Text('${a.price} د.ع',style:const TextStyle(color:green,fontWeight:FontWeight.bold,fontSize:16))])),IconButton(tooltip:'المفضلة',onPressed:()=>toggleFavorite(a),icon:Icon(favorites.contains(a.id)?Icons.favorite:Icons.favorite_border,color:favorites.contains(a.id)?Colors.red:green))]))));

  Widget addPage()=>ListView(padding:const EdgeInsets.all(17),children:[const Text('إضافة إعلان جديد',style:TextStyle(fontSize:23,fontWeight:FontWeight.bold)),const SizedBox(height:16),TextField(controller:nameController,decoration:const InputDecoration(labelText:'اسم الحيوان أو الطير',border:OutlineInputBorder())),const SizedBox(height:11),DropdownButtonFormField<String>(value:category,decoration:const InputDecoration(labelText:'القسم',border:OutlineInputBorder()),items:categories.where((x)=>x!='الكل').map((x)=>DropdownMenuItem(value:x,child:Text(x))).toList(),onChanged:(v){if(v!=null)setState(()=>category=v);}),const SizedBox(height:11),DropdownButtonFormField<String>(value:city,decoration:const InputDecoration(labelText:'المحافظة',border:OutlineInputBorder()),items:cities.map((x)=>DropdownMenuItem(value:x,child:Text(x))).toList(),onChanged:(v){if(v!=null)setState(()=>city=v);}),const SizedBox(height:11),TextField(controller:priceController,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'السعر بالدينار العراقي',border:OutlineInputBorder())),const SizedBox(height:11),TextField(controller:phoneController,keyboardType:TextInputType.phone,decoration:const InputDecoration(labelText:'رقم الهاتف',border:OutlineInputBorder())),const SizedBox(height:11),TextField(controller:descriptionController,maxLines:4,decoration:const InputDecoration(labelText:'وصف الحيوان وتفاصيله',hintText:'العمر والحالة والمعلومات المهمة...',border:OutlineInputBorder(),alignLabelWithHint:true)),const SizedBox(height:20),const Text('صور الإعلان (حد أقصى 10)',style:TextStyle(fontWeight:FontWeight.bold,fontSize:17)),Wrap(spacing:8,children:[OutlinedButton.icon(onPressed:publishing?null:pickImages,icon:const Icon(Icons.photo_library),label:const Text('المعرض')),OutlinedButton.icon(onPressed:publishing?null:takePhoto,icon:const Icon(Icons.camera_alt),label:const Text('الكاميرا'))]),if(selectedImages.isNotEmpty)SizedBox(height:105,child:ListView(scrollDirection:Axis.horizontal,children:selectedImages.asMap().entries.map((e)=>Padding(padding:const EdgeInsets.only(left:8),child:Stack(children:[ClipRRect(borderRadius:BorderRadius.circular(9),child:Image.file(File(e.value.path),width:100,height:100,fit:BoxFit.cover)),Positioned(top:0,right:0,child:IconButton(onPressed:publishing?null:()=>setState(()=>selectedImages.removeAt(e.key)),icon:const Icon(Icons.cancel,color:Colors.red)))]))).toList())),const SizedBox(height:18),const Text('فيديو الإعلان (اختياري)',style:TextStyle(fontWeight:FontWeight.bold,fontSize:17)),Wrap(spacing:8,children:[OutlinedButton.icon(onPressed:publishing?null:()=>chooseVideo(true),icon:const Icon(Icons.videocam),label:const Text('تسجيل فيديو')),OutlinedButton.icon(onPressed:publishing?null:()=>chooseVideo(false),icon:const Icon(Icons.video_library),label:const Text('من المعرض'))]),if(selectedVideo!=null)ListTile(leading:const Icon(Icons.video_file),title:Text(selectedVideo!.name,maxLines:1,overflow:TextOverflow.ellipsis),trailing:IconButton(onPressed:publishing?null:()=>setState(()=>selectedVideo=null),icon:const Icon(Icons.delete,color:Colors.red))),const SizedBox(height:22),FilledButton.icon(onPressed:publishing?null:publishAnimal,icon:publishing?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)):const Icon(Icons.publish),label:Padding(padding:const EdgeInsets.all(13),child:Text(publishing?'جاري النشر...':'نشر الإعلان',style:const TextStyle(fontSize:17))))]);
  Widget accountPage()=>Center(child:Padding(padding:const EdgeInsets.all(25),child:Column(mainAxisAlignment:MainAxisAlignment.center,children:[const Icon(Icons.storefront,size:76,color:green),const SizedBox(height:12),const Text('سوق الحيوان العراقي',style:TextStyle(fontSize:23,fontWeight:FontWeight.bold)),const SizedBox(height:8),const Text('منصة عراقية لعرض وشراء الحيوانات والطيور.',textAlign:TextAlign.center),const SizedBox(height:18),OutlinedButton.icon(onPressed:()=>setState(()=>page=1),icon:const Icon(Icons.favorite),label:const Text('عرض المفضلة')),const Text('المفضلة محفوظة على هذا الجهاز فقط.',style:TextStyle(color:Colors.black54,fontSize:12))])));
  void details(Animal a)=>Navigator.push(context,MaterialPageRoute(builder:(_)=>AnimalDetails(animal:a,isFavorite:favorites.contains(a.id),onFavorite:()=>toggleFavorite(a),onCall:()=>callSeller(a.phone),onWhatsApp:()=>whatsappSeller(a.phone,a.name),onVideo:()=>openVideo(a.video!),onReport:()=>reportAnimal(a))));
}

class AnimalDetails extends StatefulWidget {
  final Animal animal; final bool isFavorite; final VoidCallback onFavorite,onCall,onWhatsApp,onVideo,onReport;
  const AnimalDetails({super.key,required this.animal,required this.isFavorite,required this.onFavorite,required this.onCall,required this.onWhatsApp,required this.onVideo,required this.onReport});
  @override State<AnimalDetails> createState()=>_AnimalDetailsState();
}
class _AnimalDetailsState extends State<AnimalDetails>{late bool favorite;@override void initState(){super.initState();favorite=widget.isFavorite;}
  @override Widget build(BuildContext context){final a=widget.animal;return Directionality(textDirection:TextDirection.rtl,child:Scaffold(appBar:AppBar(title:const Text('تفاصيل الإعلان'),actions:[IconButton(onPressed:(){setState(()=>favorite=!favorite);widget.onFavorite();},icon:Icon(favorite?Icons.favorite:Icons.favorite_border))]),body:ListView(padding:const EdgeInsets.all(17),children:[if(a.images.isNotEmpty)SizedBox(height:250,child:PageView(children:a.images.map((u)=>ClipRRect(borderRadius:BorderRadius.circular(12),child:Image.network(u,fit:BoxFit.cover,errorBuilder:(_,__,___)=>const Center(child:Icon(Icons.broken_image,size:45))))).toList()))else Center(child:Text(a.emoji,style:const TextStyle(fontSize:90))),const SizedBox(height:16),Text(a.name,style:const TextStyle(fontSize:25,fontWeight:FontWeight.bold)),const SizedBox(height:7),Text('${a.price} دينار عراقي',style:const TextStyle(fontSize:22,color:green,fontWeight:FontWeight.bold)),const SizedBox(height:8),Text('${a.category} • ${a.city}'),const Divider(height:25),const Text('وصف الإعلان',style:TextStyle(fontSize:17,fontWeight:FontWeight.bold)),const SizedBox(height:6),Text(a.description.isEmpty?'لا يوجد وصف':a.description),if(a.video!=null&&a.video!.isNotEmpty)ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.play_circle,color:green),title:const Text('مشاهدة فيديو الإعلان'),onTap:widget.onVideo),const SizedBox(height:15),FilledButton.icon(onPressed:widget.onWhatsApp,icon:const Icon(Icons.chat),label:const Text('مراسلة عبر واتساب')),OutlinedButton.icon(onPressed:widget.onCall,icon:const Icon(Icons.call),label:const Text('اتصال بالبائع')),TextButton.icon(onPressed:widget.onReport,icon:const Icon(Icons.flag_outlined,color:Colors.red),label:const Text('الإبلاغ عن الإعلان',style:TextStyle(color:Colors.red)))])));}
}
