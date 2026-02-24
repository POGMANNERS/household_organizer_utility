import 'package:house_management_app/models/utilities/utility_data.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseInterface
{
  static final DatabaseInterface instance = DatabaseInterface._init();
  static Database? _database;

  DatabaseInterface._init();

  Future<Database> get database async{
    if(_database != null) return _database!;
    _database = await _initDB('house_management.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async
  {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 2,
      onCreate: _createDB,
    );
  }

  Future _createDB(Database db, int version) async
  {
    await db.execute('''
      CREATE TABLE utilities
      (
        utilityName TEXT PRIMARY KEY,
        provider TEXT,
        billingDay INTEGER
      )
      
    ''');

  }

  Future<void> insertUtility(UtilityData utility) async
  {
    final db = await instance.database;
    await db.insert(
      'utilities',
      utility.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<UtilityData>> getAllUtilities() async
  {
    final db = await instance.database;
    final result = await db.query('utilities');
    final List<UtilityData> data = result.map((json) => UtilityData.fromJson(json)).toList();
    return data;
  }

  Future close() async
  {
    final db = await instance.database;
    db.close();
  }

}