// SPDX-FileCopyrightText: 2019-Present Christian Kußowski
// SPDX-FileCopyrightText: 2019-Present Contributors to FluffyChat
//
// SPDX-License-Identifier: AGPL-3.0-or-later

import 'package:fluffychat/config/setting_keys.dart';
import 'package:fluffychat/l10n/l10n.dart';
import 'package:fluffychat/widgets/adaptive_dialogs/show_text_input_dialog.dart';
import 'package:fluffychat/widgets/matrix.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ConfigViewer extends StatefulWidget {
  const ConfigViewer({super.key});

  @override
  State<ConfigViewer> createState() => _ConfigViewerState();
}

class _ConfigViewerState extends State<ConfigViewer> {
  String _searchQuery = '';

  static const _settingLabels = <String, String>{
    'textMessageMaxLength': '消息最大长度',
    'messagePreviewMaxLines': '消息预览最大行数',
    'audioRecordingNumChannels': '音频录制声道数',
    'audioRecordingAutoGain': '音频录制自动增益',
    'audioRecordingEchoCancel': '音频录制回声消除',
    'audioRecordingNoiseSuppress': '音频录制降噪',
    'audioRecordingBitRate': '音频录制比特率',
    'audioRecordingSamplingRate': '音频录制采样率',
    'showNoGoogle': '显示无 Google 服务提示',
    'unifiedPushRegistered': '统一推送注册状态',
    'unifiedPushEndpoint': '统一推送端点',
    'pushNotificationsGatewayUrl': '推送通知网关地址',
    'pushNotificationsPusherFormat': '推送通知格式',
    'renderHtml': '渲染 HTML 消息',
    'fontSizeFactor': '字体大小比例',
    'hideRedactedEvents': '隐藏已撤回事件',
    'hideUnknownEvents': '隐藏未知事件',
    'autoplayImages': '自动播放图片',
    'sendTypingNotifications': '发送正在输入通知',
    'sendPublicReadReceipts': '发送公开已读回执',
    'swipeRightToLeftToReply': '从右向左滑动回复',
    'sendOnEnter': '按回车键发送消息',
    'displayNavigationRail': '显示导航栏',
    'shareKeysWith': '密钥共享范围',
    'noEncryptionWarningShown': '已显示未加密警告',
    'displayChatDetailsColumn': '显示聊天详情侧栏',
    'applicationName': '应用名称',
    'defaultHomeserver': '默认主服务器',
    'colorSchemeSeedInt': '主题颜色种子值',
    'emojiSuggestionLocale': '表情建议语言',
    'enableSoftLogout': '启用软注销',
    'enableMatrixNativeOIDC': '启用 Matrix 原生 OIDC 登录',
    'presetHomeserver': '预设主服务器',
    'welcomeText': '欢迎语',
    'website': '网站地址',
    'logoUrl': '应用图标地址',
    'privacyPolicy': '隐私政策地址',
    'tos': '服务条款地址',
    'sendTimelineEventTimeout': '时间线事件发送超时',
    'webNotificationSound': '网页通知声音',
    'chatFilter': '聊天筛选方式',
    'hideRoomsInSpaces': '在空间中隐藏聊天室',
    'showThumbnailsInTimeline': '在时间线中显示缩略图',
    'doubleTapToReact': '双击消息发送回应',
    'doubleTapReaction': '双击时使用的回应',
    'benchmarksInLogs': '在日志中记录性能数据',
    'autoSendErrorReports': '自动发送错误报告',
    'knownErrorHashes': '已知错误哈希列表',
    'checkForUpdates': '检查更新',
    'lastUpdateCheckDate': '上次检查更新的日期',
    'fallbackLiveKitInstance': '备用 LiveKit 服务器',
    'roomCreationMaxInvite': '创建聊天室时最多邀请人数',
  };

  String _settingLabel(String name) => _settingLabels[name] ?? name;

  Future<void> _changeSetting(
    AppSettings appSetting,
    SharedPreferences store,
    String initialValue,
  ) async {
    if (appSetting is AppSettings<bool>) {
      await appSetting.setItem(!(initialValue == 'true'));
      setState(() {});
      return;
    }

    final value = await showTextInputDialog(
      context: context,
      title: _settingLabel(appSetting.name),
      hintText: appSetting.defaultValue.toString(),
      initialText: initialValue,
    );
    if (value == null) return;

    if (appSetting is AppSettings<String>) {
      await appSetting.setItem(value);
    }
    if (appSetting is AppSettings<int>) {
      await appSetting.setItem(int.parse(value));
    }
    if (appSetting is AppSettings<double>) {
      await appSetting.setItem(double.parse(value));
    }

    setState(() {});
  }

  Future<void> _reset() async {
    await AppSettings.reset();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final normalizedQuery = _searchQuery.trim().toLowerCase();
    final filteredSettings = AppSettings.values
        .where((setting) {
          if (normalizedQuery.isEmpty) return true;
          return setting.name.toLowerCase().contains(normalizedQuery) ||
              _settingLabel(setting.name).toLowerCase().contains(
                normalizedQuery,
              );
        })
        .toList(growable: false);

    return Scaffold(
      appBar: AppBar(
        title: Text(L10n.of(context).advancedConfigurations),
        leading: BackButton(onPressed: () => context.go('/')),
        actions: [
          TextButton(onPressed: _reset, child: Text(L10n.of(context).reset)),
        ],
      ),
      body: Column(
        crossAxisAlignment: .stretch,
        children: [
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(16),
            color: theme.colorScheme.errorContainer,
            child: Text(
              '手动修改高级配置尚未经过完整测试，请谨慎操作。修改配置可能导致应用异常，相关风险由使用者自行承担。',
              style: TextStyle(color: theme.colorScheme.onErrorContainer),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              onChanged: (value) => setState(() => _searchQuery = value),
              decoration: InputDecoration(
                hintText: '搜索配置项',
                prefixIcon: const Icon(Icons.search),
                border: const OutlineInputBorder(),
                isDense: true,
                filled: true,
                fillColor: theme.colorScheme.surfaceContainerHighest.withAlpha(
                  128,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.builder(
              itemCount: filteredSettings.length,
              itemBuilder: (context, i) {
                final store = Matrix.of(context).store;
                final appSetting = filteredSettings[i];
                var value = '';
                if (appSetting is AppSettings<String>) {
                  value = appSetting.value;
                }
                if (appSetting is AppSettings<int>) {
                  value = appSetting.value.toString();
                }
                if (appSetting is AppSettings<bool>) {
                  return SwitchListTile.adaptive(
                    title: Text(_settingLabel(appSetting.name)),
                    subtitle: Text(appSetting.value ? '已启用' : '已关闭'),
                    value: appSetting.value,
                    onChanged: (value) =>
                        _changeSetting(appSetting, store, (!value).toString()),
                  );
                }
                if (appSetting is AppSettings<double>) {
                  value = appSetting.value.toString();
                }
                return ListTile(
                  title: Text(_settingLabel(appSetting.name)),
                  subtitle: Text(value),
                  onTap: () => _changeSetting(appSetting, store, value),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
