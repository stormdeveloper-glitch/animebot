# R8 Room'ning generatsiya qilingan *_Impl sinflarini o'chirib yuboradi -> WorkManager ishga tushishda crash.
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class androidx.work.impl.WorkDatabase_Impl { *; }
