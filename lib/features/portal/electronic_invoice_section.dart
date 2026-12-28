import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class ElectronicInvoiceConfig {
  ElectronicInvoiceConfig._();

  static const String listUrl =
      'https://portal.tnut.edu.vn/api/rms/w-locdshoadondientu';
  static const String downloadVnptUrl =
      'https://portal.tnut.edu.vn/api/rms/w-taihoadondientuvnpt';
}

class ElectronicInvoiceItem {
  const ElectronicInvoiceItem({
    required this.maSinhVien,
    required this.tenDayDu,
    required this.ngaySinh,
    required this.maLop,
    required this.idPhieuThu,
    required this.soHoaDon,
    required this.tienPhieuThu,
    required this.ngayThuChi,
    required this.ngayLapHoaDon,
    required this.nguoiLapHoaDon,
    required this.hocKy,
    required this.ghiChu,
  });

  final String maSinhVien;
  final String tenDayDu;
  final String ngaySinh;
  final String maLop;
  final String idPhieuThu; // Giữ kiểu String vì là số nguyên âm 64-bit
  final String soHoaDon;
  final double tienPhieuThu;
  final DateTime? ngayThuChi;
  final DateTime? ngayLapHoaDon;
  final String nguoiLapHoaDon;
  final int hocKy;
  final String ghiChu;

  DateTime? get effectiveDate => ngayLapHoaDon ?? ngayThuChi;

  factory ElectronicInvoiceItem.fromJson(Map<String, dynamic> json) {
    final rawAmount = json['tien_phieu_thu'];
    final double amount = rawAmount is num
        ? rawAmount.toDouble()
        : (double.tryParse(rawAmount?.toString() ?? '') ?? 0);

    final rawSemester = json['hoc_ky'];
    final int semester = rawSemester is num
        ? rawSemester.toInt()
        : (int.tryParse(rawSemester?.toString() ?? '') ?? 0);

    return ElectronicInvoiceItem(
      maSinhVien: json['ma_sinh_vien']?.toString() ?? '',
      tenDayDu: json['ten_day_du']?.toString() ?? '',
      ngaySinh: json['ngay_sinh']?.toString() ?? '',
      maLop: json['ma_lop']?.toString() ?? '',
      idPhieuThu: json['id_phieu_thu']?.toString() ?? '',
      soHoaDon: json['so_hoa_don']?.toString() ?? '',
      tienPhieuThu: amount,
      ngayThuChi: DateTime.tryParse(json['ngay_thu_chi']?.toString() ?? ''),
      ngayLapHoaDon:
          DateTime.tryParse(json['ngay_lap_hoa_don']?.toString() ?? ''),
      nguoiLapHoaDon: json['nguoi_lap_hoa_don']?.toString() ?? '',
      hocKy: semester,
      ghiChu: json['ghi_chu']?.toString() ?? '',
    );
  }
}

class ElectronicInvoiceList {
  const ElectronicInvoiceList({
    required this.totalItems,
    required this.totalPages,
    required this.isViettel,
    required this.isVnpt,
    required this.isMisa,
    required this.isWintech,
    required this.isDreamsoft,
    required this.items,
  });

  final int totalItems;
  final int totalPages;
  final bool isViettel;
  final bool isVnpt;
  final bool isMisa;
  final bool isWintech;
  final bool isDreamsoft;
  final List<ElectronicInvoiceItem> items;

  String get providerName {
    if (isVnpt) return 'VNPT';
    if (isViettel) return 'Viettel';
    if (isMisa) return 'MISA';
    if (isWintech) return 'Wintech';
    if (isDreamsoft) return 'Dreamsoft';
    return '';
  }

  factory ElectronicInvoiceList.fromJson(Map<String, dynamic> json) {
    final rawList = json['ds_hoa_don_dien_tu'];
    final items = rawList is List
        ? rawList
            .whereType()
            .map(
              (e) => ElectronicInvoiceItem.fromJson(
                Map<String, dynamic>.from(e),
              ),
            )
            .toList()
        : <ElectronicInvoiceItem>[];

    final rawTotal = json['total_items'];
    final totalItems = rawTotal is num
        ? rawTotal.toInt()
        : (int.tryParse(rawTotal?.toString() ?? '') ?? items.length);

    final rawPages = json['total_pages'];
    final totalPages = rawPages is num
        ? rawPages.toInt()
        : (int.tryParse(rawPages?.toString() ?? '') ?? 1);

    return ElectronicInvoiceList(
      totalItems: totalItems,
      totalPages: totalPages < 1 ? 1 : totalPages,
      isViettel: json['is_viettel'] == true,
      isVnpt: json['is_vnpt'] == true,
      isMisa: json['is_misa'] == true,
      isWintech: json['is_wintech'] == true,
      isDreamsoft: json['is_dreamsoft'] == true,
      items: items,
    );
  }
}

enum ElectronicInvoicePayloadType { pdf, url, html, unknown }

class ElectronicInvoiceDownloadResult {
  const ElectronicInvoiceDownloadResult({
    required this.type,
    required this.fileName,
    required this.contentType,
    required this.statusCode,
    this.pdfBytes,
    this.url,
    this.rawText,
  });

  final ElectronicInvoicePayloadType type;