查看连接器列表
```shell
curl.exe http://localhost:18083/connectors
```

添加连接器
```shell
curl.exe -i -X POST -H "Accept:application/json" -H "Content-Type:application/json" http://localhost:18083/connectors/ -d '@mysql-cdc.json'
```