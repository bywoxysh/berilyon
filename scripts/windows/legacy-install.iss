; Transitional cleanup for upgrading the former Windows client.
[InstallDelete]
Type: files; Name: "{userdesktop}\QubeCord Flutter {#ChannelTitle}.lnk"
Type: filesandordirs; Name: "{userprograms}\QubeCord Flutter {#ChannelTitle}"

[Code]
procedure StopLegacyClient();
var
  ResultCode: Integer;
begin
  Exec(ExpandConstant('{sys}\taskkill.exe'), '/F /IM qubecord_flutter.exe', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
end;
