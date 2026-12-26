# Hasan Technology Android

Flutter Android shop app for Hasan Technology.

## Build APK

GitHub Actions-এর **Build Android APK** workflow-এ গিয়ে **Run workflow** চাপুন। Build সফল হলে Actions run-এর Artifacts থেকে `hasan-technology-release-apk` ZIP ডাউনলোড করে APK বের করুন।

## Backend

Supabase project URL ও publishable key `lib/main.dart`-এ configured. Database-এ `products` table থাকতে হবে; columns: `id`, `brand`, `model`, `price`, `stock_quantity`, `description`, `specifications`, `image_urls`, `is_active`, `created_at`.

Admin email: `mogmusic001@gmail.com`. Supabase Auth-এ এই ইমেইলের user তৈরি/verify করতে হবে। Admin access-এর RLS policy-ও Supabase-এ সঠিকভাবে configure থাকতে হবে.

This is an MVP starter. Online order checkout, payment gateway verification, shipping workflow and production security review are not yet complete.


## ক্যাটালগ আপডেট
বাংলাদেশের বাজারদর, অফিসিয়াল/আনঅফিসিয়াল মূল্য এবং RAM/ROM ভ্যারিয়েন্টভিত্তিক মূল্য পরিচালনা যুক্ত করা হয়েছে।
