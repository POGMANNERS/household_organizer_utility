import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:house_management_app/pages/appliance/appliance_page.dart';
import 'package:house_management_app/pages/home_page.dart';
import 'package:house_management_app/pages/note/note_page.dart';
import 'package:house_management_app/pages/shopping/shopping_list_page.dart';
import 'package:house_management_app/pages/subscriptions_page.dart';
import 'package:house_management_app/pages/utilities_page.dart';
import 'package:house_management_app/state/global_state.dart';
import 'package:provider/provider.dart';

import '../forms/group_form.dart';
import '../forms/user_form.dart';
import '../l10n/app_localizations.dart';
import '../models/group_data.dart';
import '../models/user_data.dart';

void main() async
{
  WidgetsFlutterBinding.ensureInitialized();
  // This enables the app to draw behind the system navigation bar.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  runApp(
    ChangeNotifierProvider(
      create: (_) => GlobalState()..loadData(),
      child: const MyApp(),
    )
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "Epic",//AppLocalizations.of(context)!.app_name,
      theme: ThemeData(
        // This is the theme of your application.
        //
        // TRY THIS: Try running your application with "flutter run". You'll see
        // the application has a purple toolbar. Then, without quitting the app,
        // try changing the seedColor in the colorScheme below to Colors.green
        // and then invoke "hot reload" (save your changes or press the "hot
        // reload" button in a Flutter-supported IDE, or press "r" if you used
        // the command line to start the app).
        //
        // Notice that the counter didn't reset back to zero; the application
        // state is not lost during the reload. To reset the state, use hot
        // restart instead.
        //
        // This works for code too, not just values: Most code changes can be
        // tested with just a hot reload.
        //colorScheme: ColorScheme.fromSeed(seedColor: Colors.black),
        colorScheme: const ColorScheme(
          brightness: Brightness.light,

          //primary: Color(0xFF00b291), //BAKON APPROVED
          primary: Color(0xFFe55c2e), //The primary color of your application is used for major UI elements like the app bar and the floating action button.
          //onPrimary: Color(0xffd0edff), ////BAKON APPROVED
          onPrimary: Color(0xfff3f0e9), //The color used for text and icons displayed on top of the primary color.
          inversePrimary: Colors.black, //A color that contrasts with the primary color. It is used for elements that need to stand out against the primary color.

          //secondary: Color(0xFF00b291), ////BAKON APPROVED
          secondary: Color(0xFFe55c2e), //The secondary color is used for accents and highlights, such as in buttons and links.
          onSecondary: Colors.black, //The color used for text and icons displayed on top of the secondary color.

          error: Colors.red, //The error color is used to indicate errors or warnings in the UI, such as in form validation messages.
          onError: Colors.white, //The color used for text and icons displayed on top of the error color.

          //surface: Color(0xffd0edff), //BAKON APPROVED
          surface: Color(0xfff3f0e9),
          inverseSurface: Colors.green,
          onSurface: Colors.black,

        ),
        useMaterial3: true,
      ),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const MyHomePage(title: 'Flutter Demo Home Page'),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});

  // This widget is the home page of your application. It is stateful, meaning
  // that it has a State object (defined below) that contains fields that affect
  // how it looks.

  // This class is the configuration for the state. It holds the values (in this
  // case the title) provided by the parent (in this case the App widget) and
  // used by the build method of the State. Fields in a Widget subclass are
  // always marked "final".

  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  UserData? _user;
  GroupData? _group;

  @override
  initState()
  {
    super.initState();
  }

  int _selectedIndex = 0;

  // List of screens for switching
  final List<Widget> _screens = [
    HomePage(),
    UtilitiesPage(),
    SubscriptionsPage(),
    NotesPage(),
    AppliancePage(),
    ShoppingListPage(),
    Center(child: Text("ℹ️ About Page", style: TextStyle(fontSize: 24))),
  ];

  // Function to update the screen
  void _changeScreen(int index) {
    setState(() {
      _selectedIndex = index;
    });
    Navigator.pop(context); // Close the drawer after selecting an item
  }

  @override
  Widget build(BuildContext context) {
    var colorScheme = Theme.of(context).colorScheme;
    final globalState = context.watch<GlobalState>();
    _user = globalState.currentUser;
    _group = globalState.currentGroup;

    final List<String> pageNames = [
      AppLocalizations.of(context)!.home,
      AppLocalizations.of(context)!.utilities,
      AppLocalizations.of(context)!.subscriptions,
      AppLocalizations.of(context)!.notes,
      AppLocalizations.of(context)!.appliances,
      AppLocalizations.of(context)!.shopping,
      AppLocalizations.of(context)!.about
    ];

   /*Widget page;
    switch (_selectedIndex) {
      case 0:
        page = HomePage();break;
      case 1:
        page = UtilitiesPage();break;
      case 2:
        page = NotesPage();break;
      case 3:
        page = AppliancePage();break;
      case 4:
        page = ShoppingListPage();break;
      default:
        throw UnimplementedError('no widget for $_selectedIndex');
    }*/

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        // Make the nav bar transparent
        systemNavigationBarColor: Colors.transparent,
        // Make the nav bar icons dark for better contrast on light backgrounds
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        appBar: AppBar(
          centerTitle: true,
          title: Text(pageNames[_selectedIndex]),
          leading: Builder(
            builder: (context) => IconButton(
              icon: Icon(Icons.auto_awesome_motion_sharp),
              onPressed: () => Scaffold.of(context).openDrawer(), // Opens drawer
            ),
          ),
        ),
      
        drawer: Drawer( // Navigation Drawer
          child: Column(
            children: [
              DrawerHeader(
                padding: EdgeInsets.all(16),
                //decoration: BoxDecoration(color: Colors.blue),
                curve: Curves.easeInOut,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    TextButton.icon(
                      label: Text(_user != null ? _user?.name ?? "" : AppLocalizations.of(context)!.create_a_user, style: TextStyle( fontSize: 18)),
                        icon: Icon(Icons.manage_accounts, size: 30,),
                        onPressed: () async {
                          final result = await showModalBottomSheet
                            (
                            context: context,
                            isScrollControlled: true,
                            builder: (context) => UserForm(user: _user),
                          );
                          if (result=='success')
                          {
                            await globalState.loadData();
                          }
                        },
                    ),
                    if(_group != null)
                      TextButton.icon(
                        onPressed: () async {
                          final result = await showModalBottomSheet
                            (
                            context: context,
                            isScrollControlled: true,
                            builder: (context) => GroupForm(group: _group),
                          );
                          if (result=='success')
                          {
                            await globalState.loadData();
                          }
                        },
                        icon: Icon(Icons.groups, size: 30,),
                        label: Text(_group!.name, style: TextStyle( fontSize: 18))
                      )
                  ],
                ),
              ),
              _user == null ? SizedBox.shrink() :
              ListTile(
                leading: Icon(Icons.sync_alt),
                title: Text(AppLocalizations.of(context)!.sync),
                selected: _selectedIndex == 0, // Highlight selected item
                onTap: () => _changeScreen(0),
              ),
              _user == null ? SizedBox.shrink() :
              ListTile(
                leading: Icon(Icons.house_outlined),
                title: Text(AppLocalizations.of(context)!.utilities),
                selected: _selectedIndex == 1, // Highlight selected item
                onTap: () => _changeScreen(1),
              ),
              _user == null ? SizedBox.shrink() :
              ListTile(
                leading: Icon(Icons.subscriptions_outlined),
                title: Text(AppLocalizations.of(context)!.subscriptions),
                selected: _selectedIndex == 2, // Highlight selected item
                onTap: () => _changeScreen(2),
              ),
              _user == null ? SizedBox.shrink() :
              ListTile(
                leading: Icon(Icons.sticky_note_2_outlined),
                title: Text(AppLocalizations.of(context)!.notes),
                selected: _selectedIndex == 3,
                onTap: () => _changeScreen(3),
              ),
              _user == null ? SizedBox.shrink() :
              ListTile(
                leading: Icon(Icons.kitchen_outlined),
                title: Text(AppLocalizations.of(context)!.appliances),
                selected: _selectedIndex == 4,
                onTap: () => _changeScreen(4),
              ),
              _user == null ? SizedBox.shrink() :
              ListTile(
                leading: Icon(Icons.shopping_cart_outlined),
                title: Text(AppLocalizations.of(context)!.shopping),
                selected: _selectedIndex == 5,
                onTap: () => _changeScreen(5),
              ),
              Spacer(),
              Padding(
                padding: EdgeInsets.all(16),
                child: Text(AppLocalizations.of(context)!.copyright, style: TextStyle(color: colorScheme.onSurface.withValues(alpha: 0.6))),
              ),
            ],
          ),
        ),
        body: _screens[_selectedIndex],
      ),
    );
  }
}