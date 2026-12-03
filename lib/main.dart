import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart' as p;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

const bg = Color(0xFF011A1D), panel = Color(0xFF002F33), teal = Color(0xFF216369);
const sand = Color(0xFFCEAA92), ivory = Color(0xFFF9E1D1), muted = Color(0xFF9BB0B0);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppDb.instance.database;
  runApp(const MemoraApp());
}

class AppDb {
  AppDb._();
  static final instance = AppDb._();
  Database? _db;
  Future<Database> get database async {
    if (_db != null) return _db!;
    final path = p.join(await getDatabasesPath(), 'memora.db');
    _db = await openDatabase(path, version: 1, onCreate: (db, v) async {
      await db.execute('''CREATE TABLE notes(id INTEGER PRIMARY KEY AUTOINCREMENT,title TEXT NOT NULL,content TEXT NOT NULL,category TEXT NOT NULL DEFAULT 'عام',color INTEGER NOT NULL DEFAULT 0,is_pinned INTEGER NOT NULL DEFAULT 0,is_archived INTEGER NOT NULL DEFAULT 0,is_deleted INTEGER NOT NULL DEFAULT 0,created_at TEXT NOT NULL,updated_at TEXT NOT NULL)''');
      await db.execute('''CREATE TABLE events(id INTEGER PRIMARY KEY AUTOINCREMENT,title TEXT NOT NULL,description TEXT NOT NULL,event_date TEXT NOT NULL)''');
      await db.execute('''CREATE TABLE goals(id INTEGER PRIMARY KEY AUTOINCREMENT,title TEXT NOT NULL,description TEXT NOT NULL,target_date TEXT NOT NULL,progress INTEGER NOT NULL DEFAULT 0,completed INTEGER NOT NULL DEFAULT 0)''');
      await db.execute('CREATE INDEX notes_updated_idx ON notes(updated_at)');
    });
    return _db!;
  }
  Future<List<Map<String,Object?>>> notes({String filter = 'active', String query = ''}) async {
    final d=await database;
    String where='is_deleted=0 AND is_archived=0';
    if(filter=='archive') where='is_deleted=0 AND is_archived=1';
    if(filter=='trash') where='is_deleted=1';
    if(query.trim().isNotEmpty) where += " AND (title LIKE ? OR content LIKE ? OR category LIKE ?)";
    final args=query.trim().isEmpty? <Object?>[]:['%$query%','%$query%','%$query%'];
    return d.query('notes',where:where,whereArgs:args,orderBy:'is_pinned DESC, updated_at DESC');
  }
  Future<void> saveNote({int? id, required String title, required String content, required String category}) async {
    final d=await database, now=DateTime.now().toIso8601String();
    final data={'title':title.trim().isEmpty?'ملاحظة جديدة':title.trim(),'content':content,'category':category,'updated_at':now};
    if(id==null) await d.insert('notes',{...data,'created_at':now});
    else await d.update('notes',data,where:'id=?',whereArgs:[id]);
  }
  Future<void> flag(int id,String field,int value) async => (await database).update('notes',{field:value},where:'id=?',whereArgs:[id]);
  Future<void> deleteNote(int id,{bool permanent=false}) async {
    final d=await database;
    if(permanent) { await d.delete('notes',where:'id=?',whereArgs:[id]); }
    else { await d.update('notes',{'is_deleted':1},where:'id=?',whereArgs:[id]); }
  }
}

class MemoraApp extends StatefulWidget { const MemoraApp({super.key}); @override State<MemoraApp> createState()=>_MemoraAppState(); }
class _MemoraAppState extends State<MemoraApp> {
  bool light=false;
  @override void initState(){super.initState(); _load();}
  Future<void> _load() async {final p=await SharedPreferences.getInstance(); if(mounted)setState(()=>light=p.getBool('light')??false);}
  Future<void> setLight(bool v) async {final p=await SharedPreferences.getInstance(); await p.setBool('light',v); setState(()=>light=v);}
  @override Widget build(BuildContext context)=>MaterialApp(
    debugShowCheckedModeBanner:false, title:'MEMORA',
    locale:const Locale('ar'), supportedLocales:const [Locale('ar'),Locale('en')],
    localizationsDelegates:GlobalMaterialLocalizations.delegates,
    theme:ThemeData(useMaterial3:true, brightness:light?Brightness.light:Brightness.dark,
      scaffoldBackgroundColor:light?const Color(0xFFF5F0EB):bg,
      colorScheme:ColorScheme.fromSeed(seedColor:teal,brightness:light?Brightness.light:Brightness.dark,
        surface:light?const Color(0xFFFFFCF8):panel,primary:light?teal:const Color(0xFF6AADB0)),
      fontFamily:'Cairo', appBarTheme:const AppBarTheme(backgroundColor:Colors.transparent,elevation:0,centerTitle:false),
      inputDecorationTheme:InputDecorationTheme(filled:true,fillColor:light?Colors.black.withOpacity(.04):Colors.white.withOpacity(.045),
        border:OutlineInputBorder(borderRadius:BorderRadius.circular(16),borderSide:BorderSide.none),
        contentPadding:const EdgeInsets.symmetric(horizontal:16,vertical:14)),
    ),
    home: HomeShell(light:light,onTheme:setLight));
}

class HomeShell extends StatefulWidget {
  final bool light; final ValueChanged<bool> onTheme;
  const HomeShell({super.key,required this.light,required this.onTheme});
  @override State<HomeShell> createState()=>_HomeShellState();
}
class _HomeShellState extends State<HomeShell> {
  int tab=0; String search=''; int refresh=0;
  final titles=['الرئيسية','ملاحظاتي','التقويم','أهدافي'];
  void reload()=>setState(()=>refresh++);
  @override Widget build(BuildContext context){
    final pages=[
      Dashboard(onOpenNotes:()=>setState(()=>tab=1),onAdd:()=>editNote(),refresh:refresh),
      NotesPage(refresh:refresh,onEdit:(n)=>editNote(note:n),onChanged:reload),
      CalendarPage(refresh:refresh),
      GoalsPage(refresh:refresh),
    ];
    return Scaffold(body:SafeArea(child:IndexedStack(index:tab,children:pages)),
      floatingActionButton:tab==1||tab==0?FloatingActionButton(backgroundColor:sand,foregroundColor:bg,onPressed:()=>editNote(),child:const Icon(Icons.add_rounded)):null,
      bottomNavigationBar:Padding(padding:const EdgeInsets.fromLTRB(14,4,14,12),child:ClipRRect(borderRadius:BorderRadius.circular(28),child:NavigationBar(
        height:68,selectedIndex:tab,onDestinationSelected:(v)=>setState(()=>tab=v),
        backgroundColor:widget.light?const Color(0xFFE9E1D8):const Color(0xE6003034),
        indicatorColor:widget.light?const Color(0xFFCEAA92):const Color(0xFF216369),
        destinations:const [
          NavigationDestination(icon:Icon(Icons.home_outlined),selectedIcon:Icon(Icons.home_rounded),label:'الرئيسية'),
          NavigationDestination(icon:Icon(Icons.notes_outlined),selectedIcon:Icon(Icons.notes_rounded),label:'الملاحظات'),
          NavigationDestination(icon:Icon(Icons.calendar_month_outlined),selectedIcon:Icon(Icons.calendar_month),label:'التقويم'),
          NavigationDestination(icon:Icon(Icons.track_changes_outlined),selectedIcon:Icon(Icons.track_changes),label:'الأهداف'),
        ]))));
  }
  Future<void> editNote({Map<String,Object?>? note}) async {
    await Navigator.push(context,MaterialPageRoute(builder:(_)=>NoteEditor(note:note)));
    reload();
  }
}

class GlassCard extends StatelessWidget {
  final Widget child; final EdgeInsets padding;
  const GlassCard({super.key,required this.child,this.padding=const EdgeInsets.all(16)});
  @override Widget build(BuildContext context)=>Container(padding:padding,
    decoration:BoxDecoration(color:Theme.of(context).brightness==Brightness.dark?Colors.white.withOpacity(.055):Colors.white,
      borderRadius:BorderRadius.circular(22),border:Border.all(color:Theme.of(context).brightness==Brightness.dark?Colors.white.withOpacity(.10):teal.withOpacity(.12)),
      boxShadow:[BoxShadow(color:Colors.black.withOpacity(.08),blurRadius:18,offset:const Offset(0,7))]),child:child);
}

class Dashboard extends StatelessWidget {
  final VoidCallback onOpenNotes,onAdd; final int refresh;
  const Dashboard({super.key,required this.onOpenNotes,required this.onAdd,required this.refresh});
  @override Widget build(BuildContext context)=>FutureBuilder<List<Map<String,Object?>>>(
    key:ValueKey(refresh),future:AppDb.instance.notes(),builder:(c,s){
      final list=s.data??[];
      final hour=DateTime.now().hour;
      final greeting=hour<12?'صباح الخير':hour<18?'مساء الخير':'طاب مساؤك';
      return ListView(padding:const EdgeInsets.fromLTRB(20,20,20,100),children:[
        Row(children:[Container(width:46,height:46,decoration:BoxDecoration(color:teal,borderRadius:BorderRadius.circular(15)),child:const Icon(Icons.auto_awesome_mosaic,color:ivory)),
          const SizedBox(width:12),const Text('MEMORA',style:TextStyle(fontSize:18,fontWeight:FontWeight.w900,letterSpacing:2)),const Spacer(),
          IconButton(onPressed:()=>Navigator.push(c,MaterialPageRoute(builder:(_)=>SettingsPage())),icon:const Icon(Icons.tune_rounded))]),
        const SizedBox(height:28),Text(greeting,style:const TextStyle(color:muted,fontSize:15)),
        const SizedBox(height:5),const Text('مساحتك الشخصية',style:TextStyle(fontSize:29,fontWeight:FontWeight.w800)),
        const SizedBox(height:6),Text(DateFormat('EEEE، d MMMM yyyy','ar').format(DateTime.now()),style:const TextStyle(color:muted)),
        const SizedBox(height:22),
        GestureDetector(onTap:onOpenNotes,child:GlassCard(child:Row(children:[const Icon(Icons.search,color:muted),const SizedBox(width:12),const Text('ابحث في أفكارك وملاحظاتك',style:TextStyle(color:muted)),const Spacer(),const Icon(Icons.arrow_forward_ios,size:14)]))),
        const SizedBox(height:16),Row(children:[
          Expanded(child:GlassCard(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Icon(Icons.sticky_note_2_outlined,color:sand),const SizedBox(height:12),Text('${list.length}',style:const TextStyle(fontSize:26,fontWeight:FontWeight.bold)),const Text('ملاحظة محفوظة',style:TextStyle(color:muted,fontSize:12))]))),
          const SizedBox(width:12),Expanded(child:GlassCard(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Icon(Icons.bolt,color:sand),const SizedBox(height:12),const Text('دون اتصال',style:TextStyle(fontSize:20,fontWeight:FontWeight.bold)),const Text('بياناتك على جهازك',style:TextStyle(color:muted,fontSize:12))])))]),
        const SizedBox(height:22),Row(children:[const Expanded(child:Text('أحدث الملاحظات',style:TextStyle(fontSize:19,fontWeight:FontWeight.bold))),TextButton(onPressed:onOpenNotes,child:const Text('عرض الكل'))]),
        if(list.isEmpty) GlassCard(child:Column(children:[const Icon(Icons.edit_note,size:38,color:muted),const SizedBox(height:8),const Text('مساحتك تبدأ بفكرة'),const SizedBox(height:4),const Text('أنشئ أول ملاحظة واحتفظ بما يهمك',style:TextStyle(color:muted)),TextButton(onPressed:onAdd,child:const Text('إنشاء ملاحظة'))]))
        else ...list.take(4).map((n)=>Padding(padding:const EdgeInsets.only(bottom:10),child:GlassCard(child:Row(children:[if((n['is_pinned'] as int)==1)const Icon(Icons.push_pin,size:16,color:sand),const SizedBox(width:8),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(n['title'] as String,style:const TextStyle(fontWeight:FontWeight.bold)),const SizedBox(height:4),Text((n['content'] as String).replaceAll('\n',' '),maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(color:muted,fontSize:12))]))])))),
        const SizedBox(height:10),GlassCard(child:Row(children:[const Icon(Icons.shield_outlined,color:sand),const SizedBox(width:10),const Expanded(child:Text('خصوصيتك أولاً — لا حسابات ولا مزامنة سحابية.',style:TextStyle(fontSize:12,color:muted)))]))
      ]);
    });
}

class NotesPage extends StatefulWidget {
  final int refresh; final ValueChanged<Map<String,Object?>> onEdit; final VoidCallback onChanged;
  const NotesPage({super.key,required this.refresh,required this.onEdit,required this.onChanged});
  @override State<NotesPage> createState()=>_NotesPageState();
}
class _NotesPageState extends State<NotesPage>{
  String query='',filter='active'; bool grid=true;
  @override Widget build(BuildContext context)=>FutureBuilder<List<Map<String,Object?>>>(
    key:ValueKey('${widget.refresh}-$query-$filter'),future:AppDb.instance.notes(filter:filter,query:query),builder:(c,s){
      final notes=s.data??[];
      return ListView(padding:const EdgeInsets.fromLTRB(20,24,20,100),children:[
        Row(children:[const Expanded(child:Text('ملاحظاتي',style:TextStyle(fontSize:28,fontWeight:FontWeight.w800))),IconButton(onPressed:()=>setState(()=>grid=!grid),icon:Icon(grid?Icons.view_list:Icons.grid_view))]),
        const SizedBox(height:14),TextField(onChanged:(v)=>setState(()=>query=v),decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'ابحث في الملاحظات...')),
        const SizedBox(height:14),Wrap(spacing:8,children:[
          for(final f in ['active','archive','trash']) ChoiceChip(label:Text({'active':'الكل','archive':'الأرشيف','trash':'المحذوفات'}[f]!),selected:filter==f,onSelected:(_)=>setState(()=>filter=f))]),
        const SizedBox(height:16),
        if(notes.isEmpty) const Padding(padding:EdgeInsets.only(top:60),child:Center(child:Column(children:[Icon(Icons.inbox_outlined,size:48,color:muted),SizedBox(height:12),Text('لا توجد ملاحظات هنا',style:TextStyle(color:muted))])))
        else if(grid) Wrap(spacing:10,runSpacing:10,children:notes.map((n)=>SizedBox(width:(MediaQuery.of(context).size.width-50)/2,child:_noteCard(n))).toList())
        else ...notes.map((n)=>Padding(padding:const EdgeInsets.only(bottom:10),child:_noteCard(n))),
      ]);
    });
  Widget _noteCard(Map<String,Object?> n)=>GestureDetector(onTap:()=>widget.onEdit(n),child:GlassCard(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Row(children:[Expanded(child:Text(n['title'] as String,maxLines:1,overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.bold))),if((n['is_pinned'] as int)==1)const Icon(Icons.push_pin,size:15,color:sand)]),
    const SizedBox(height:8),Text((n['content'] as String).isEmpty?'لا يوجد محتوى':n['content'] as String,maxLines:5,overflow:TextOverflow.ellipsis,style:const TextStyle(color:muted,fontSize:12)),
    const SizedBox(height:10),Row(children:[Text(n['category'] as String,style:const TextStyle(color:sand,fontSize:11)),const Spacer(),PopupMenuButton<String>(padding:EdgeInsets.zero,onSelected:(v)async{
      final id=n['id'] as int;
      if(v=='pin')await AppDb.instance.flag(id,'is_pinned',(n['is_pinned'] as int)==1?0:1);
      if(v=='archive')await AppDb.instance.flag(id,'is_archived',1);
      if(v=='restore')await AppDb.instance.flag(id,'is_deleted',0);
      if(v=='delete')await AppDb.instance.deleteNote(id);
      if(v=='permanent')await AppDb.instance.deleteNote(id,permanent:true);
      widget.onChanged();
    },itemBuilder:(_)=>[
      if(filter!='trash')PopupMenuItem(value:'pin',child:Text((n['is_pinned'] as int)==1?'إلغاء التثبيت':'تثبيت')),
      if(filter=='active')const PopupMenuItem(value:'archive',child:Text('أرشفة')),
      if(filter=='trash')const PopupMenuItem(value:'restore',child:Text('استعادة')),
      if(filter!='trash')const PopupMenuItem(value:'delete',child:Text('نقل إلى المحذوفات')),
      if(filter=='trash')const PopupMenuItem(value:'permanent',child:Text('حذف نهائي')),
    ],child:const Icon(Icons.more_horiz,size:20))])
  ])));
}

class NoteEditor extends StatefulWidget {
  final Map<String,Object?>? note;
  const NoteEditor({super.key,this.note});
  @override State<NoteEditor> createState()=>_NoteEditorState();
}
class _NoteEditorState extends State<NoteEditor>{
  late final TextEditingController title,content; final category=TextEditingController(text:'عام');
  bool saving=false;
  @override void initState(){super.initState();title=TextEditingController(text:widget.note?['title'] as String? ?? '');content=TextEditingController(text:widget.note?['content'] as String? ?? '');category.text=widget.note?['category'] as String? ?? 'عام';}
  Future<void> save() async {
    if(saving)return; setState(()=>saving=true);
    await AppDb.instance.saveNote(id:widget.note?['id'] as int?,title:title.text,content:content.text,category:category.text);
    if(mounted){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تم حفظ الملاحظة على جهازك')));Navigator.pop(context);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:Text(widget.note==null?'ملاحظة جديدة':'تعديل الملاحظة'),actions:[TextButton(onPressed:save,child:const Text('حفظ'))]),
    body:ListView(padding:const EdgeInsets.all(20),children:[
      TextField(controller:title,style:const TextStyle(fontSize:25,fontWeight:FontWeight.bold),decoration:const InputDecoration(hintText:'عنوان الملاحظة',border:InputBorder.none)),
      Text('آخر تعديل: ${DateFormat('yyyy/MM/dd – HH:mm').format(DateTime.now())}',style:const TextStyle(color:muted,fontSize:11)),
      const SizedBox(height:16),TextField(controller:category,decoration:const InputDecoration(labelText:'التصنيف',prefixIcon:Icon(Icons.folder_outlined))),
      const SizedBox(height:16),TextField(controller:content,minLines:14,maxLines:null,keyboardType:TextInputType.multiline,textDirection:TextDirection.rtl,style:const TextStyle(fontSize:16,height:1.7),decoration:const InputDecoration(hintText:'اكتب أفكارك هنا...',border:InputBorder.none)),
      const SizedBox(height:20),const Text('يتم حفظ الملاحظة عند الضغط على «حفظ».',style:TextStyle(color:muted,fontSize:12))
    ]));
}

class CalendarPage extends StatefulWidget {final int refresh; const CalendarPage({super.key,required this.refresh}); @override State<CalendarPage> createState()=>_CalendarPageState();}
class _CalendarPageState extends State<CalendarPage>{
  DateTime month=DateTime.now(),selected=DateTime.now();
  Future<List<Map<String,Object?>>> get events async => (await AppDb.instance.database).query('events',where:'event_date LIKE ?',whereArgs:['${DateFormat('yyyy-MM-dd').format(selected)}%'],orderBy:'event_date');
  @override Widget build(BuildContext context){
    final first=DateTime(month.year,month.month,1), days=DateTime(month.year,month.month+1,0).day;
    final offset=(first.weekday)%7;
    return ListView(padding:const EdgeInsets.all(20),children:[
      const Text('التقويم',style:TextStyle(fontSize:28,fontWeight:FontWeight.w800)),const SizedBox(height:18),
      GlassCard(child:Column(children:[
        Row(children:[IconButton(onPressed:()=>setState(()=>month=DateTime(month.year,month.month-1)),icon:const Icon(Icons.chevron_left)),Expanded(child:Center(child:Text(DateFormat('MMMM yyyy','ar').format(month),style:const TextStyle(fontWeight:FontWeight.bold,fontSize:18)))),IconButton(onPressed:()=>setState(()=>month=DateTime(month.year,month.month+1)),icon:const Icon(Icons.chevron_right))]),
        const Row(mainAxisAlignment:MainAxisAlignment.spaceAround,children:[Text('أحد'),Text('إثنين'),Text('ثلاثاء'),Text('أربعاء'),Text('خميس'),Text('جمعة'),Text('سبت')]),
        const SizedBox(height:12),Wrap(children:List.generate(offset+days,(i){if(i<offset)return const SizedBox(width:40,height:44);final d=i-offset+1, date=DateTime(month.year,month.month,d), active=date.year==selected.year&&date.month==selected.month&&date.day==selected.day;return SizedBox(width:(MediaQuery.of(context).size.width-72)/7,height:44,child:TextButton(onPressed:()=>setState(()=>selected=date),style:TextButton.styleFrom(backgroundColor:active?teal:null,shape:const CircleBorder()),child:Text('$d',style:TextStyle(color:active?ivory:null))));}))
      ])),
      const SizedBox(height:20),Row(children:[Expanded(child:Text('أحداث ${DateFormat('d MMMM','ar').format(selected)}',style:const TextStyle(fontSize:18,fontWeight:FontWeight.bold))),IconButton(onPressed:addEvent,icon:const Icon(Icons.add_circle,color:sand))]),
      FutureBuilder<List<Map<String,Object?>>>(future:events,builder:(c,s)=>Column(children:(s.data??[]).map((e)=>Padding(padding:const EdgeInsets.only(bottom:8),child:GlassCard(child:Row(children:[const Icon(Icons.event,color:sand),const SizedBox(width:12),Expanded(child:Text(e['title'] as String)),IconButton(onPressed:()async{await (await AppDb.instance.database).delete('events',where:'id=?',whereArgs:[e['id']]);setState((){});},icon:const Icon(Icons.delete_outline))])))).toList()))
    ]);
  }
  Future<void> addEvent() async {
    final c=TextEditingController(); final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('حدث جديد'),content:TextField(controller:c,decoration:const InputDecoration(hintText:'عنوان الحدث')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),TextButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('إضافة'))]));
    if(ok==true&&c.text.trim().isNotEmpty){await (await AppDb.instance.database).insert('events',{'title':c.text.trim(),'description':'','event_date':DateTime(selected.year,selected.month,selected.day).toIso8601String()});setState((){});}
  }
}

class GoalsPage extends StatefulWidget {final int refresh; const GoalsPage({super.key,required this.refresh}); @override State<GoalsPage> createState()=>_GoalsPageState();}
class _GoalsPageState extends State<GoalsPage>{
  Future<List<Map<String,Object?>>> get goals async=>(await AppDb.instance.database).query('goals',orderBy:'completed ASC,id DESC');
  @override Widget build(BuildContext context)=>FutureBuilder<List<Map<String,Object?>>>(future:goals,builder:(c,s){
    final data=s.data??[];
    return ListView(padding:const EdgeInsets.fromLTRB(20,24,20,100),children:[
      Row(children:[const Expanded(child:Text('أهدافي',style:TextStyle(fontSize:28,fontWeight:FontWeight.w800))),IconButton(onPressed:addGoal,icon:const Icon(Icons.add_circle,color:sand,size:30))]),
      const SizedBox(height:16),if(data.isEmpty)const GlassCard(child:Text('ابدأ بهدف صغير، وامنحه الاستمرارية.',style:TextStyle(color:muted)))
      else ...data.map((g)=>Padding(padding:const EdgeInsets.only(bottom:12),child:GlassCard(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[Expanded(child:Text(g['title'] as String,style:const TextStyle(fontWeight:FontWeight.bold,fontSize:17))),Checkbox(value:(g['completed'] as int)==1,onChanged:(v)async{await (await AppDb.instance.database).update('goals',{'completed':v==true?1:0,'progress':v==true?100:g['progress']},where:'id=?',whereArgs:[g['id']]);setState((){});})]),
        Text(g['description'] as String,style:const TextStyle(color:muted,fontSize:12)),const SizedBox(height:14),
        LinearProgressIndicator(value:(g['progress'] as int)/100,backgroundColor:teal.withOpacity(.25),color:sand,minHeight:6),
        Row(children:[Text('${g['progress']}%',style:const TextStyle(color:sand)),const Spacer(),Text('الموعد: ${g['target_date']}',style:const TextStyle(color:muted,fontSize:11))]),
        Slider(value:(g['progress'] as int).toDouble(),min:0,max:100,divisions:20,onChanged:(v)async{await (await AppDb.instance.database).update('goals',{'progress':v.round()},where:'id=?',whereArgs:[g['id']]);setState((){});})
      ])))),
    ]);
  });
  Future<void> addGoal() async {
    final t=TextEditingController(),d=TextEditingController();
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('إنشاء هدف'),content:Column(mainAxisSize:MainAxisSize.min,children:[TextField(controller:t,decoration:const InputDecoration(labelText:'عنوان الهدف')),TextField(controller:d,decoration:const InputDecoration(labelText:'الوصف'))]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),TextButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('حفظ'))]));
    if(ok==true&&t.text.trim().isNotEmpty){await (await AppDb.instance.database).insert('goals',{'title':t.text.trim(),'description':d.text,'target_date':DateFormat('yyyy-MM-dd').format(DateTime.now().add(const Duration(days:30))),'progress':0,'completed':0});setState((){});}
  }
}

class SettingsPage extends StatefulWidget {const SettingsPage({super.key}); @override State<SettingsPage> createState()=>_SettingsPageState();}
class _SettingsPageState extends State<SettingsPage>{
  bool light=false;
  @override void initState(){super.initState();SharedPreferences.getInstance().then((p){if(mounted)setState(()=>light=p.getBool('light')??false);});}
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('الإعدادات')),body:ListView(padding:const EdgeInsets.all(20),children:[
    const Text('المظهر',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),const SizedBox(height:10),
    GlassCard(child:SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('الوضع الفاتح'),subtitle:const Text('التبديل بين Midnight و Ivory',style:TextStyle(color:muted)),value:light,onChanged:(v)async{final p=await SharedPreferences.getInstance();await p.setBool('light',v);setState(()=>light=v);(context.findAncestorStateOfType<_MemoraAppState>())?.setLight(v);})),
    const SizedBox(height:20),const Text('البيانات',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)),const SizedBox(height:10),
    GlassCard(child:Column(children:[
      ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.download_outlined,color:sand),title:const Text('تصدير الملاحظات JSON'),subtitle:const Text('إنشاء نسخة نصية قابلة للنقل',style:TextStyle(color:muted)),onTap:exportNotes),
      const Divider(),ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.delete_forever_outlined,color:sand),title:const Text('حذف جميع البيانات'),onTap:clearData)
    ])),
    const SizedBox(height:24),const Center(child:Column(children:[Icon(Icons.auto_awesome_mosaic,color:sand,size:34),SizedBox(height:8),Text('MEMORA',style:TextStyle(fontWeight:FontWeight.w900,letterSpacing:3)),Text('Designed & Developed by IYAD',style:TextStyle(color:muted,fontSize:12)),Text('© 2026 MEMORA. All Rights Reserved.',style:TextStyle(color:muted,fontSize:10))]))
  ]));
  Future<void> exportNotes() async {
    final rows=await AppDb.instance.notes(filter:'active');
    final encoded=rows.map((e)=>'${e['title']}\n${e['content']}\n').join('\n---\n');
    await showDialog(context:context,builder:(ctx)=>AlertDialog(title:const Text('نسخة الملاحظات'),content:SingleChildScrollView(child:SelectableText(encoded.isEmpty?'لا توجد ملاحظات للتصدير':encoded)),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('إغلاق'))]));
  }
  Future<void> clearData() async {
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('حذف جميع البيانات؟'),content:const Text('سيتم حذف الملاحظات والأحداث والأهداف نهائياً.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('إلغاء')),TextButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('حذف'))]));
    if(ok==true){final d=await AppDb.instance.database;await d.delete('notes');await d.delete('events');await d.delete('goals');if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تم حذف البيانات المحلية')));}
  }
}
