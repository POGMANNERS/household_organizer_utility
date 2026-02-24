/*
  Future<void> insertUser(UserData user) async
  {
    final db = await instance.database;
    await db.insert(
      'user',
      user.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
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

    Future<void> deleteUtility(String utilityName) async
  {
    final db = await instance.database;
    await db.delete(
      'utilities',
      where: 'utilityName = ?',
      whereArgs: [utilityName],
    );
  }

    Future<void> insertMeter(MeterData meter) async
  {
    final db = await instance.database;
    await db.insert(
      'meters',
      meter.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

    Future<void> deleteMeter(int meterId) async
  {
    final db = await instance.database;
    await db.delete(
      'meters',
      where: 'meterId = ?',
      whereArgs: [meterId],
    );
  }

    Future<void> insertMeterStat(MeterStatData meterStat) async
  {
    final db = await instance.database;
    await db.insert(
      'meterStats',
      meterStat.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

    Future<void> deleteMeterStat(String meterStatId) async
  {
    final db = await instance.database;
    await db.delete(
      'meterStats',
      where: 'statId = ?',
      whereArgs: [meterStatId],
    );
  }

    Future<void> insertSubscription(SubscriptionData subscription) async
  {
    final db = await instance.database;
    await db.insert(
      'subscriptions',
      subscription.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

    Future<void> deleteSubscription(int subscriptionId) async
  {
    final db = await instance.database;
    await db.delete(
      'subscriptions',
      where: 'subscriptionId = ?',
      whereArgs: [subscriptionId],
    );
  }

    Future<void> insertNote(NoteData note) async
  {
    final db = await instance.database;
    await db.insert(
      'notes',
      note.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

    Future<void> deleteNote(String noteId) async
  {
    final db = await instance.database;
    await db.update(
      'notes',
      {'isDeleted': 1},
      where: 'noteId = ?',
      whereArgs: [noteId],
    );
  }

    Future<void> insertTag(TagData tag) async
  {
    final db = await instance.database;
    await db.insert(
      'tags',
      tag.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

    Future<void> deleteTag(String tagId) async
  {
    final db = await instance.database;
    await db.update(
      'tags',
      {'isDeleted': 1},
      where: 'tagId = ?',
      whereArgs: [tagId],
    );
  }

    Future<void> insertAppliance(ApplianceData appliance) async
  {
    final db = await instance.database;
    await db.insert(
      'appliances',
      appliance.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

    Future<void> deleteAppliance(String applianceId) async
  {
    final db = await instance.database;
    await db.update(
      'appliances',
      {'isDeleted': 1},
      where: 'applianceId = ?',
      whereArgs: [applianceId],
    );
  }

    Future<void> insertAttachment(AttachmentData attachment) async
  {
    final db = await instance.database;
    await db.insert(
      'attachments',
      attachment.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

    Future<void> deleteAttachment(String attachmentId) async
  {
    final db = await instance.database;
    await db.update(
      'attachments',
      {'isDeleted': 1},
      where: 'attachmentId = ?',
      whereArgs: [attachmentId],
    );
  }

  Future<List<UtilityData>> getAllUtilities() async
  {
    final db = await instance.database;
    final result = await db.query('utilities');
    final List<UtilityData> data = result.map((json) => UtilityData.fromJson(json)).toList();
    return data;
  }

  Future<List<MeterData>> getAllMeters() async
  {
    final db = await instance.database;
    final result = await db.query('meters');
    final List<MeterData> data = result.map((json) => MeterData.fromJson(json)).toList();
    return data;
  }

  Future<List<MeterStatData>> getAllMeterStats() async
  {
    final db = await instance.database;
    final result = await db.query('meterStats');
    final List<MeterStatData> data = result.map((json) => MeterStatData.fromJson(json)).toList();
    return data;
  }

  Future<List<SubscriptionData>> getAllSubscriptions() async
  {
    final db = await instance.database;
    final result = await db.query('subscriptions');
    final List<SubscriptionData> data = result.map((json) => SubscriptionData.fromJson(json)).toList();
    return data;
  }

  Future<List<NoteData>> getAllNotes(bool includeDeleted) async
  {
    final db = await instance.database;
    final result = includeDeleted ? await db.query('notes') : await db.query('notes', where: 'isDeleted = ?', whereArgs: [0]);
    final List<NoteData> data = result.map((json) => NoteData.fromJson(json)).toList();
    return data;
  }

  Future<List<TagData>> getAllTags(bool includeDeleted) async
  {
    final db = await instance.database;
    final result = includeDeleted ?  await db.query('tags') : await db.query('tags', where: 'isDeleted = ?', whereArgs: [0]);
    final List<TagData> data = result.map((json) => TagData.fromJson(json)).toList();
    return data;
  }

    Future<List<ApplianceData>> getAllAppliances(bool includeDeleted) async
  {
    final db = await instance.database;
    final result = includeDeleted ? await db.query('appliances') : await db.query('appliances', where: 'isDeleted = ?', whereArgs: [0]);
    final List<ApplianceData> data = result.map((json) => ApplianceData.fromJson(json)).toList();
    return data;
  }
*/