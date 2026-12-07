# Airbyte로 jaffle_shop 원본을 bronze에 적재한다

Local Cluster의 Airbyte가 버킷 `source`의 원본 CSV를 읽고, 버킷 `local`의 bronze 경로에 쓴다. 경로 규칙은 ADR [lakehouse/0005](../../docs/adr/lakehouse/0005-airbyte-hive-path-and-layer-catalog.md) §2~3을 따른다.
**상태: 2026-12-07 Airbyte 2.6.0(S3 source v4.17.1)에서 이 절차대로 `stores` 6행을 적재하고, DuckDB `bronze.jaffle_shop.stores`로 6행을 읽었다.**

```
읽기: s3://source/jaffle_shop/raw_stores.csv
쓰기: s3://local/bronze/jaffle_shop/stores/system_id=sample1/dt=<YYYY-MM-DD>/hr=<HH>/data_<epoch>_0.csv.gz
```

버킷 `source`와 `local`은 Mac의 `lakehouse/source/`와 `lakehouse/s3-local/`이다([README](../README.md) "Lakehouse 버킷"). `dt`, `hr`, `epoch`는 sync 시작 시각(UTC)이다.

## 1. 준비

1. Local Cluster를 설치한다([README](../README.md) 2장).
2. `lakehouse/`에서 `pipeline/run.sh pipeline/jaffle_shop/_sample/00_source.sql`을 실행한다.
   `lakehouse/source/jaffle_shop/`에 `raw_*.csv` 5개가 있다.
3. `http://airbyte.localhost`에 로그인한다. 계정은 `local.secret.yaml`의 `airbyte.admin`이다.

> **CAUTION:** Pod 안에서 `*.localhost`는 그 Pod 자신을 가리킨다. Airbyte 설정의 endpoint에는 클러스터 안 주소 `http://s3.s3.svc.cluster.local:7070`을 쓴다.

## 2. source (S3)

1. **Sources → New source**에서 `S3`를 고른다.
2. Source name을 `source-jaffle_shop`으로 설정한다.
3. Bucket을 `source`로 설정한다.
4. Authentication을 `IAM User`로 둔다.
5. AWS Access Key ID와 AWS Secret Access Key에 `local.secret.yaml`의 `s3.accessKey`와 `s3.secretKey`를 넣는다.
6. 첫 번째 **Advanced**를 연다.
7. Endpoint를 `http://s3.s3.svc.cluster.local:7070`으로 설정한다.
8. AWS Region을 `us-east-1`로 설정한다.
9. Delivery Method를 `Replicate Records`로 둔다.
10. Streams에서 **Add**를 누른다.
11. stream의 Name을 `stores`로 설정한다.
12. Format을 `CSV Format`으로 설정한다. Header Definition은 `From CSV`로 둔다.
13. Globs의 `**`를 지우고 `jaffle_shop/raw_stores.csv`를 넣는다.
14. **Save & Test**를 누른다.
    source 화면(`source-jaffle_shop`)이 열린다.

## 3. destination (S3)

1. **Destinations → New destination**에서 `S3`를 고른다.
2. Destination name을 `lake-bronze`로 설정한다.
3. Access Key ID와 Secret Access Key에 source와 같은 값을 넣는다.
4. S3 Bucket Name을 `local`로 설정한다.
5. S3 Bucket Path를 `bronze`로 설정한다.
6. S3 Bucket Region을 `us-east-1`로 설정한다.
7. Output Format을 `CSV: Comma-Separated Values`로 설정한다.
8. Compression을 `GZIP`으로 설정한다.

> **CAUTION:** Flattening의 기본값 `No flattening`은 레코드 전체를 `_airbyte_data` 열 하나에 쓴다. 그러면 `bronze.jaffle_shop.stores`가 원본 열을 찾지 못한다. Flattening은 `Root level flattening`으로 설정한다.

9. Output Format 아래의 **Advanced**를 열고, Flattening을 `Root level flattening`으로 설정한다.
10. 맨 아래 **Advanced**를 연다.
11. S3 Endpoint를 `http://s3.s3.svc.cluster.local:7070`으로 설정한다.
12. S3 Path Format을 `${STREAM_NAME}/${NAMESPACE}/dt=${YEAR}-${MONTH}-${DAY}/hr=${HOUR}/data_${EPOCH}_`로 설정한다.
13. File Name Pattern은 비워 둔다.
14. **Save & Test**를 누른다.
    destination 화면(`lake-bronze`)이 열린다.

## 4. connection

1. **Connections → New connection**에서 source `source-jaffle_shop`과 destination `lake-bronze`를 고른다.
   Select streams 단계에 stream `stores`가 보인다.
2. stream `stores`가 켜져 있는지 확인한다.

> **WARNING:** `Overwrite` 모드를 쓰지 않는다. 이전 sync 파일이 지워져 이력이 사라진다. `Append`를 쓴다.

3. stream `stores`의 Sync mode를 `Full refresh | Append`로 설정한다.
4. **Next**를 누른다.
5. Connection name을 `source-jaffle_shop → lake-bronze`로 둔다.
6. Schedule type을 `Manual`로 설정한다.
7. Destination Namespace를 `Custom format`으로 설정하고, 값을 `system_id=sample1`로 설정한다.
8. Stream Prefix를 `jaffle_shop/`으로 설정한다.
   예시 줄이 `"projects" -> "jaffle_shop/projects"`다.
9. **Set up connection**을 누른다.

## 5. 실행과 확인

1. connection 화면에서 **Sync now**를 누른다.
   Active Streams의 `jaffle_shop/stores`가 `Synced`, `6 loaded`다.
2. `http://s3.localhost/ui`의 Explorer에서 `local/bronze/jaffle_shop/stores/`를 연다.
   `system_id=sample1/dt=…/hr=…/data_<epoch>_0.csv.gz`가 있다.
3. `lakehouse/pipeline/`에서 아래 명령을 실행한다.

   ```bash
   duckdb -c ".read _init/base.sql" -c ".read _catalog/jaffle_shop/bronze.sql" \
     -c "SELECT count(*) FROM bronze.jaffle_shop.stores"
   ```

   결과가 `6`이다.

> **NOTE:** Airbyte는 원본 열 앞뒤에 열을 더한다. 앞에는 `_airbyte_raw_id`, `_airbyte_extracted_at`, `_airbyte_meta`, `_airbyte_generation_id`가 붙고, 뒤에는 `_ab_source_file_url`, `_ab_source_file_last_modified`가 붙는다. bronze view는 열 이름으로 읽으므로 원본 열은 그대로 읽힌다.

> **NOTE:** silver 단계(`20_silver_order_lines.sql`)는 Kestra 파일 이름(`<실행 시각>_<실행 ID>.csv`)으로 실행을 고른다. 이 가이드가 만든 파일은 silver가 고르지 않는다.
