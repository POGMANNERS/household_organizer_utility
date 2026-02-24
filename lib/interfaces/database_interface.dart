import 'dart:io';

import 'package:house_management_app/models/appliance_data.dart';
import 'package:house_management_app/models/group_data.dart';
import 'package:house_management_app/models/shopping_list_data.dart';
import 'package:house_management_app/models/subscription_data.dart';
import 'package:house_management_app/models/utilities/utility_data.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:uuid/uuid.dart';

import '../models/attachment_data.dart';
import '../models/device_data.dart';
import '../models/shopping_favourite_data.dart';
import '../models/utilities/meter_stat_data.dart';
import '../models/utilities/meter_data.dart';
import '../models/note_data.dart';
import '../models/tag_data.dart';
import '../models/user_data.dart';

class DatabaseInterface
{
  static final DatabaseInterface instance = DatabaseInterface._init();
  static Database? _database;

  DatabaseInterface._init();

  Future<Database> get database async{
    if(_database != null) return _database!;
    _database = await _initDB('house_management.db');
    await _createDB(_database!, 2);
    return _database!;
  }

  var uuid = Uuid();

  Future<Database> _initDB(String filePath) async
  {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    //deleteDatabase(path);

    return await openDatabase(
      path,
      version: 2,
      onCreate: _createDB,
    );
  }

  Future _createDB(Database db, int version) async
  {
    await db.execute('PRAGMA foreign_keys = ON');


    //await db.execute('''DROP TABLE IF EXISTS user''');
    //await db.execute('''DROP TABLE IF EXISTS devices''');
    //await db.execute('''DROP TABLE IF EXISTS groups''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS groups
      (
        id TEXT PRIMARY KEY,
        name TEXT,
        isDeleted INTEGER,
        createdAt INTEGER
      )
      ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS users
      (
        id TEXT PRIMARY KEY,
        name TEXT,
        isDeleted INTEGER,
        createdAt INTEGER
      )
    ''');
    //await db.execute('''DROP TABLE IF EXISTS devices''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS devices
      (
        id TEXT PRIMARY KEY,
        name TEXT,
        groupId TEXT,
        publicAuthKey BLOB,
        publicEncKey BLOB,
        lastSynced INTEGER,
        isDeleted INTEGER,
        FOREIGN KEY (groupId) REFERENCES groups(id)
      )
    ''');

    //await db.execute('''DROP TABLE IF EXISTS utilities''');
    //await db.execute('''DROP TABLE IF EXISTS meters''');
    //await db.execute('''DROP TABLE IF EXISTS meterStats''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS utilities
      (
        id TEXT PRIMARY KEY,
        name TEXT,
        type TEXT,
        provider TEXT,
        isDeleted INTEGER,
        lastModified INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS meters
      (
        id TEXT PRIMARY KEY,
        name TEXT,
        description TEXT,
        billingType TEXT,
        billingDay INTEGER,
        utilityId TEXT,
        isDeleted INTEGER,
        lastModified INTEGER,
        FOREIGN KEY (utilityId) REFERENCES utilities(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS meterStats
      (
        id TEXT PRIMARY KEY,
        date INTEGER,
        amount REAL,
        unit TEXT,
        meterId TEXT,
        isDeleted INTEGER,
        lastModified INTEGER,
        FOREIGN KEY (meterId) REFERENCES meters(id) ON DELETE CASCADE
      )
    ''');
    //await db.execute('''DROP TABLE IF EXISTS subscriptions''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS subscriptions
      (
        id TEXT PRIMARY KEY,
        provider TEXT,
        plan TEXT,
        beginDate INTEGER,
        billingType TEXT,
        billingDay INTEGER,
        price REAL,
        isActive INTEGER,
        isDeleted INTEGER,
        lastModified INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS notes
      (
        id TEXT PRIMARY KEY,
        title TEXT,
        description TEXT,
        createdOn INTEGER,
        priority INTEGER,
        isValid INTEGER,
        lastModifiedBy TEXT,
        createdBy TEXT,
        isDeleted INTEGER,
        lastModified INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS tags
      (
        id TEXT PRIMARY KEY,
        title TEXT,
        description TEXT,
        isDeleted INTEGER,
        lastModified INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS noteTags
      (
        noteId TEXT,
        tagId TEXT,
        PRIMARY KEY (noteId, tagId),
        FOREIGN KEY (noteId) REFERENCES notes(id) ON DELETE CASCADE,
        FOREIGN KEY (tagId) REFERENCES tags(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS appliances
      (
        id TEXT PRIMARY KEY,
        name TEXT,
        make TEXT,
        type TEXT,
        description TEXT,
        dateOfPurchase INTEGER,
        warrantyLength INTEGER,
        store TEXT,
        isDeleted INTEGER,
        lastModified INTEGER
      )
    ''');

    //await db.execute('''DROP TABLE IF EXISTS attachments''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS attachments
      (
        id TEXT PRIMARY KEY,
        filename TEXT,
        path TEXT,
        md5hash TEXT,
        parentType TEXT,
        parentId TEXT,
        isDeleted INTEGER,
        lastModified INTEGER
      )
    ''');
    //await db.execute('''DROP TABLE IF EXISTS shoppingListItems''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS shoppingListItems
      (
        id TEXT PRIMARY KEY,
        type TEXT,
        name TEXT,
        quantity REAL,
        fulfilledQuantity REAL,
        unit TEXT,
        shop TEXT,
        createdOn INTEGER,
        lastModifiedBy TEXT,
        createdBy TEXT,
        isDeleted INTEGER,
        lastModified INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS shoppingFavouriteItems
      (
        id TEXT PRIMARY KEY,
        type TEXT,
        name TEXT,
        shop TEXT,
        createdOn INTEGER,
        lastModifiedBy TEXT,
        createdBy TEXT,
        isDeleted INTEGER,
        lastModified INTEGER
      )
    ''');
  }
//GENERICS------------------------------------------------------------------------------------------------------------
  Future<void> _insert(String table, dynamic data) async
  {
    final db = await instance.database;
    try
    {
      await db.insert(
        table,
        data.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    catch (e)
    {
      print('DB insert into $table failed: $e');
      rethrow;
    }
  }

  Future<void> _delete(String table, String identifier, String id) async
  {
    final db = await instance.database;
    try
    {
      await db.update(
        table,
        {'isDeleted': 1}, // or true if you use booleans
        where: '$identifier = ?',
        whereArgs: [id],
      );
      /*await db.delete(
        table,
        where: '$identifier = ?',
        whereArgs: [id],
      );*/
    }
    catch (e)
    {
      print('DB deletion failed in $table: $e');
      rethrow;
    }
  }

  Future<Map<String, Object?>> _getById(String table, String id) async
  {
    final db = await instance.database;
    try {
      final result = await db.query(table, where: 'id = ?', whereArgs: [id], limit: 1);
      return result.isNotEmpty ? result.first : {};
    }
    catch (e) {
      print('DB get failed in $table for $id: $e');
      rethrow;
    }
  }

  Future<List<Map<String, Object?>>> _getAll(String table, bool includeDeleted, {int lastModified = -1}) async
  {
    final db = await instance.database;
    try
    {
      final List<Map<String, Object?>> result;
      if (lastModified != -1)
      {
        result = includeDeleted
            ? await db.query(table, where: 'lastModified > ?', whereArgs: [lastModified])
            : await db.query(table, where: 'isDeleted = ? AND lastModified > ?', whereArgs: [0, lastModified]);
      }
      else
      {
        result = includeDeleted ? await db.query(table) : await db.query(table, where: 'isDeleted = ?', whereArgs: [0]);
      }
      return result;
    }
    catch (e)
    {
      print('DB get failed in $table: $e');
      rethrow;
    }
  }

  Future close() async
  {
    final db = await instance.database;
    db.close();
  }

  Future<Map<String, dynamic>> getDataForSync(int lastSyncTimestamp) async
  {
    final db = await instance.database;
    final Map<String, dynamic> result = {};
    final groups = await db.query('groups', orderBy: 'createdAt DESC', where: 'isDeleted = ?', whereArgs: [0], limit: 1);
    result['groups'] = groups;
    final devices = await db.query('devices');
    result['devices'] = devices;
    final utilities = await db.query('utilities', where: 'lastModified > ?', whereArgs: [lastSyncTimestamp]);
    result['utilities'] = utilities;
    final meters = await db.query('meters', where: 'lastModified > ?', whereArgs: [lastSyncTimestamp]);
    result['meters'] = meters;
    final meterStats = await db.query('meterStats', where: 'lastModified > ?', whereArgs: [lastSyncTimestamp]);
    result['meterStats'] = meterStats;
    final subscriptions = await db.query('subscriptions', where: 'lastModified > ?', whereArgs: [lastSyncTimestamp]);
    result['subscriptions'] = subscriptions;
    final notes = await db.query('notes', where: 'lastModified > ?', whereArgs: [lastSyncTimestamp]);
    result['notes'] = notes;
    final tags = await db.query('tags', where: 'lastModified > ?', whereArgs: [lastSyncTimestamp]);
    result['tags'] = tags;
    final noteTags = await db.query('noteTags');
    result['noteTags'] = noteTags;
    final appliances = await db.query('appliances', where: 'lastModified > ?', whereArgs: [lastSyncTimestamp]);
    result['appliances'] = appliances;
    final shoppingListItems = await db.query('shoppingListItems', where: 'lastModified > ?', whereArgs: [lastSyncTimestamp]);
    result['shoppingListItems'] = shoppingListItems;
    final shoppingFavouriteItems = await db.query('shoppingFavouriteItems', where: 'lastModified > ?', whereArgs: [lastSyncTimestamp]);
    result['shoppingFavouriteItems'] = shoppingFavouriteItems;
    final attachments = await db.query('attachments', where: 'lastModified > ?', whereArgs: [lastSyncTimestamp]);
    result['attachments'] = attachments;

    return result;
  }

  Future<void> insertDataFromSync(Map<String, dynamic> data, String selfId) async
  {
    final db = await instance.database;
    try
    {
      for (dynamic table in data.keys)
      {
        List<dynamic> records = data[table];
        for (var record in records)
        {
          print('Inserting into $table: $record');
          print('Self ID: $selfId');
          if(table == 'devices' && record['id'] == selfId) continue;
          await db.insert(
            table,
            Map<String, Object?>.from(record),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
    }
    catch (e)
    {
      print('Sync insert failed: $e');
      rethrow;
    }
  }

  Future<void> emptyTable(String table) async
  {
    final db = await instance.database;
    try
    {
      await db.delete(table);
    }
    catch (e)
    {
      print('DB empty table $table failed: $e');
      rethrow;
    }
  }

  Future<void> cleanDatabase() async
  {
    print("CLEANING DATABASE");
    try {
      int? deleteBeforeThis;

      final db = await instance.database;
      final result = await db.query('devices', orderBy: 'lastSynced ASC', where: 'isDeleted = ?', whereArgs: [0], limit: 1);
      if (result.isNotEmpty)
      {
        final List<DeviceData> data = result.map((json) => DeviceData.fromJson(json)).toList();
        final DeviceData device = data.first;
        deleteBeforeThis = device.lastSynced;
      }

      final List<String> tables = ["utilities","meters","meterStats","subscriptions","notes","tags","appliances","shoppingListItems","shoppingFavouriteItems"];

      /*final tables = await db.rawQuery('''
        SELECT name FROM sqlite_master
        WHERE type='table' AND name NOT LIKE 'sqlite_%';
      ''');*/

      for (final table in tables)
      {
        final String tableName = table;//table["name"].toString();
        //if (["users","devices","attachments","noteTags"].contains(tableName)) continue;
        if (deleteBeforeThis != null)
        {
          await db.delete(
            tableName,
            where: 'lastModified < ? AND isDeleted = ?',
            whereArgs: [deleteBeforeThis,1],
          );
        }
        else
        {
          await db.delete(
            tableName,
            where: 'isDeleted = ?',
            whereArgs: [1],
          );
        }
      }

      final attachmentsResult = await db.query("attachments");
      if (deleteBeforeThis != null)
      {
        await db.delete(
          "devices",
          where: 'lastSynced < ? AND isDeleted = ?',
          whereArgs: [deleteBeforeThis,1],
        );
      }

      final List<AttachmentData> attachments = attachmentsResult.map((json) => AttachmentData.fromJson(json)).toList();
      print("Attachments length: ${attachments.length}");
      if (attachments.isNotEmpty)
      {
        for (AttachmentData attachment in attachments)
        {
          print("CHECKING ATTACHMENT TO CLEAN: ${attachment.path}");
          bool exists = true;
          switch (attachment.parentType)
          {
            case "shopping":
              final shoppingListItemsResult = await db.rawQuery(
                'SELECT EXISTS(SELECT 1 FROM shoppingListItems WHERE id = ?)',
                [attachment.parentId],
              );
              final shoppingFavouriteItemsResult = await db.rawQuery(
                'SELECT EXISTS(SELECT 1 FROM shoppingFavouriteItems WHERE id = ?)',
                [attachment.parentId],
              );
              exists = shoppingListItemsResult.first.values.first == 1 || shoppingFavouriteItemsResult.first.values.first == 1;
              break;
            default:
              final result = await db.rawQuery(
                'SELECT EXISTS(SELECT 1 FROM ${attachment.parentType} WHERE id = ?)',
                [attachment.parentId],
              );
              exists = result.first.values.first == 1;
              break;
          }
          print("Attachment: ${attachment.id} has the exists value as: $exists and isDeleted as ${attachment.isDeleted}");
          bool shouldDelete = deleteBeforeThis!=null ? (attachment.isDeleted == 1 && attachment.lastModified < deleteBeforeThis) : attachment.isDeleted == 1;
          if(!exists || shouldDelete)
          {
            final File file = File(attachment.path);
            if (await file.exists())
            {
              await file.delete();
              print("File deleted: ${attachment.path}");
            }
            else
            {
              print("File didn't exist: ${attachment.path}");
            }
            await db.delete(
              "attachments",
              where: 'id = ?',
              whereArgs: [attachment.id],
            );
          }
        }
      }
    }
    catch (e)
    {
      print("There was an error cleaning the database: $e");
      rethrow;
    }
  }

  //GROUPS AND USER------------------------------------------------------------------------------------------------------------
  Future<void> insertGroup(GroupData group) async {
    await _insert('groups', group);
  }

  Future<void> insertUser(UserData user) async {
    await _insert('users', user);
  }

  Future<UserData?> getUser(bool includeDeleted) async
  {
    List<UserData> users = (await _getAll('users', includeDeleted)).map((json) => UserData.fromJson(json)).toList();
    return users.isNotEmpty ? users.last : null;
  }

  Future<GroupData?> getGroup(bool includeDeleted) async
  {
    List<GroupData> groups = (await _getAll('groups', includeDeleted)).map((json) => GroupData.fromJson(json)).toList();
    return groups.isNotEmpty ? groups.last : null;
  }

  Future<void> deleteGroup(String groupId) async {
    await _delete('groups', 'id', groupId);
  }

  //DEVICES------------------------------------------------------------------------------------------------------------
  Future<void> insertDevice(DeviceData device) async {
    await _insert('devices', device);
  }

  Future<void> deleteDevice(String deviceId) async {
    await _delete('devices', 'id', deviceId);
  }

  Future<List<DeviceData>> getAllDevices(bool includeDeleted) async {
    final db = await instance.database;
    final result = await db.query('devices');
    final List<DeviceData> data = result.map((json) => DeviceData.fromJson(json)).toList();
    return data;
  }

  //APPLIANCES------------------------------------------------------------------------------------------------------------
  Future<void> insertAppliance(ApplianceData appliance) async {
    await _insert('appliances', appliance);
  }

  Future<void> deleteAppliance(String applianceId) async {
    await _delete('appliances', 'id', applianceId);
  }

  Future<List<ApplianceData>> getAllAppliances(bool includeDeleted) async {
    List<ApplianceData> appliances = (await _getAll('appliances', includeDeleted)).map((json) => ApplianceData.fromJson(json)).toList();
    return appliances;
  }

  //NOTES------------------------------------------------------------------------------------------------------------
  Future<void> insertNote(NoteData note) async {
    await _insert('notes', note);
  }

  Future<void> deleteNote(String noteId) async {
    await _delete('notes', 'id', noteId);
  }

  Future<List<NoteData>> getAllNotes(bool includeDeleted) async {
    List<NoteData> notes = (await _getAll('notes', includeDeleted)).map((json) => NoteData.fromJson(json)).toList();
    return notes;
  }
  
  //TAGS------------------------------------------------------------------------------------------------------------
  Future<void> insertTag(TagData tag) async {
    await _insert('tags', tag);
  }

  Future<void> deleteTag(String tagId) async {
    await _delete('tags', 'id', tagId);
  }

  Future<List<TagData>> getAllTags(bool includeDeleted) async {
    List<TagData> tags = (await _getAll('tags', includeDeleted)).map((json) => TagData.fromJson(json)).toList();
    return tags;
  }

  Future<List<String>> getTagNamesOfNote(String noteId) async
  {
    final db = await instance.database;
    final noteTagsResult =
    await db.query(
      'noteTags',
      where: 'noteId = ?',
      whereArgs: [noteId],
    );

    List<String> tagIds = noteTagsResult.map((row) => row['tagId'] as String).toList();
    return tagIds;
  }

  //NOTETAGS------------------------------------------------------------------------------------------------------------
  Future<List<TagData>> getTagsOfNote(String noteId) async
  {
    final db = await instance.database;
    final noteTagsResult =
    await db.query(
      'noteTags',
      where: 'noteId = ?',
      whereArgs: [noteId],
    );

    List<String> tagIds = noteTagsResult.map((row) => row['tagId'] as String).toList();
    final String placeholders = List.filled(tagIds.length, "?").join(", ");
    if (tagIds.isEmpty) return [];

    final result =
    await db.query(
      'tags',
      where: 'id IN ($placeholders)',
      whereArgs: tagIds,
    );

    final List<TagData> data = result.map((json) => TagData.fromJson(json)).toList();
    return data;
  }

  Future<void> insertTagsForNote(String tagId, String noteId) async
  {
    final db = await instance.database;
    await db.insert(
      'noteTags',
      {
        'tagId': tagId,
        'noteId': noteId
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  //ATTACHMENTS------------------------------------------------------------------------------------------------------------
  Future<void> insertAttachment(AttachmentData attachment) async {
    await _insert('attachments', attachment);
  }

  Future<void> deleteAttachment(String attachmentId) async {
    await _delete('attachments', 'id', attachmentId);
  }

  Future<AttachmentData> getAttachmentById(String attachmentId) async
  {
    final result = await _getById('attachments', attachmentId);
    final AttachmentData data = AttachmentData.fromJson(result);
    return data;
  }

  Future<List<AttachmentData>> getAllAttachmentsOf(String parentType, String parentId, bool includeDeleted) async
  {
    final db = await instance.database;
    final result = includeDeleted
        ? await db.query('attachments')
        : await db.query('attachments', where: 'isDeleted = ? AND parentType = ? AND parentId = ?', whereArgs: [0,parentType,parentId]);
    final List<AttachmentData> data = result.map((json) => AttachmentData.fromJson(json)).toList();
    return data;
  }
  
  //UTILITIES------------------------------------------------------------------------------------------------------------
  Future<void> insertUtility(UtilityData utility) async {
    await _insert('utilities', utility);
  }

  Future<void> deleteUtility(String utilityName) async {
    await _delete('utilities', 'id', utilityName);
  }

  Future<List<UtilityData>> getAllUtilities(bool includeDeleted) async {
    List<UtilityData> utilities = (await _getAll('utilities', includeDeleted)).map((json) => UtilityData.fromJson(json)).toList();
    return utilities;
  }

  //SUBSCRIPTIONS------------------------------------------------------------------------------------------------------------
  Future<void> insertSubscription(SubscriptionData subscription) async {
    await _insert('subscriptions', subscription);
  }

  Future<void> deleteSubscription(String subscriptionId) async {
    await _delete('subscriptions', 'id', subscriptionId);
  }

  Future<List<SubscriptionData>> getAllSubscriptions(bool includeDeleted) async {
    List<SubscriptionData> subscriptions = (await _getAll('subscriptions', includeDeleted)).map((json) => SubscriptionData.fromJson(json)).toList();
    return subscriptions;
  }

  //METERS------------------------------------------------------------------------------------------------------------
  Future<void> insertMeter(MeterData meter) async {
    await _insert('meters', meter);
  }

  Future<void> deleteMeter(String meterId) async {
    await _delete('meters', 'id', meterId);
  }

  Future<List<MeterData>> getAllMeters(bool includeDeleted) async {
    List<MeterData> meters = (await _getAll('meters', includeDeleted)).map((json) => MeterData.fromJson(json)).toList();
    return meters;
  }

  //METERSTATS------------------------------------------------------------------------------------------------------------
  Future<void> insertMeterStat(MeterStatData meterStat) async {
    await _insert('meterStats', meterStat);
  }

  Future<void> deleteMeterStat(String meterStatId) async {
    await _delete('meterStats', 'id', meterStatId);
  }

  Future<List<MeterStatData>> getAllMeterStats(bool includeDeleted) async {
    List<MeterStatData> meterStats = (await _getAll('meterStats', includeDeleted)).map((json) => MeterStatData.fromJson(json)).toList();
    return meterStats;
  }

  //SHOPPINGLISTITEMS------------------------------------------------------------------------------------------------------------
  Future<void> insertShoppingListItem(ShoppingListData item) async {
    await _insert('shoppingListItems', item);
  }

  Future<void> deleteShoppingListItem(String itemId) async {
    await _delete('shoppingListItems', 'id', itemId);
  }

  Future<List<ShoppingListData>> getAllShoppingListItems(bool includeDeleted) async {
    List<ShoppingListData> items = (await _getAll('shoppingListItems', includeDeleted)).map((json) => ShoppingListData.fromJson(json)).toList();
    return items;
  }

  //SHOPPINGFAVOURITEITEMS------------------------------------------------------------------------------------------------------------
  Future<void> insertShoppingFavouriteItem(ShoppingFavouriteData favourite) async {
    await _insert('shoppingFavouriteItems', favourite);
  }

  Future<void> deleteShoppingFavouriteItem(String favouriteId) async {
    await _delete('shoppingFavouriteItems', 'id', favouriteId);
  }

  Future<List<ShoppingFavouriteData>> getAllShoppingFavouriteItems(bool includeDeleted) async {
    List<ShoppingFavouriteData> favourites = (await _getAll('shoppingFavouriteItems', includeDeleted)).map((json) => ShoppingFavouriteData.fromJson(json)).toList();
    return favourites;
  }

  Future<ShoppingFavouriteData?> getShoppingFavouriteItem(String favouriteId) async {
    final result = await _getById('shoppingFavouriteItems', favouriteId);
    if (result.isEmpty) return null;
    final ShoppingFavouriteData data = ShoppingFavouriteData.fromJson(result);
    return data;
  }
}