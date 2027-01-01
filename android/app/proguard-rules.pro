# release 包的 R8 规则。
#
# Flutter 引擎与各插件自带 consumer 规则；这里只保留通过反射/序列化
# 访问的类，避免压缩后出现运行时找不到方法的问题。

# Flutter 引擎自带 Play 分卷（deferred components）相关引用，本项目不使用。
# 不引入 play-core 依赖，只忽略这些缺失类的警告。
-dontwarn com.google.android.play.core.**

# Flutter 嵌入层
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# 插件注册表由 GeneratedPluginRegistrant 反射调用
-keep class * extends io.flutter.embedding.engine.plugins.FlutterPlugin
-keep class * implements io.flutter.embedding.engine.plugins.FlutterPlugin

# AndroidX 生命周期与 Activity 回调
-keep class androidx.lifecycle.** { *; }

# 保持行号，崩溃栈仍可定位
-keepattributes SourceFile,LineNumberTable
-renamesourcefileattribute SourceFile

# 桌面小部件 Provider 由系统通过 manifest 反射实例化
-keep public class site.foxzzz.yayaji.widget.** extends android.appwidget.AppWidgetProvider { *; }
