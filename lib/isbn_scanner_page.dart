import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

class IsbnScannerPage extends StatefulWidget {
  const IsbnScannerPage({super.key});

  @override
  _IsbnScannerPageState createState() => _IsbnScannerPageState();
}

class _IsbnScannerPageState extends State<IsbnScannerPage> {
  final MobileScannerController _scannerController = MobileScannerController(
    // 限制只掃描條碼 (ISBN)
    formats: [BarcodeFormat.ean13, BarcodeFormat.ean8],
  );
  bool _isScanCompleted = false;

  @override
  void dispose() {
    _scannerController.dispose();
    super.dispose();
  }

  // 處理掃描到的結果
  void _handleBarcode(BarcodeCapture capture) {
    if (_isScanCompleted) return; // 避免重複觸發

    // 取得第一個掃到的條碼
    final Barcode? barcode = capture.barcodes.firstOrNull;
    if (barcode != null && barcode.rawValue != null) {
      _isScanCompleted = true; // 標記為已掃描
      final String isbn = barcode.rawValue!;
      // 成功掃描，將 ISBN 傳回上一頁 (SellBookPage)
      if (mounted) {
        Navigator.pop(context, isbn);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('掃描 ISBN'),
        backgroundColor: const Color(0xFF364970),
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          // 相機預覽
          MobileScanner(
            controller: _scannerController,
            onDetect: _handleBarcode,
          ),
          
          // 掃描框輔助 (示意)
          Center(
            child: Container(
              height: 200,
              width: MediaQuery.of(context).size.width * 0.8,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.red, width: 2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.camera_alt, color: Colors.white, size: 50),
                  SizedBox(height: 10),
                  Text(
                    '請對準書本背面的 ISBN 條碼',
                    style: TextStyle(color: Colors.white, backgroundColor: Colors.black54),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}