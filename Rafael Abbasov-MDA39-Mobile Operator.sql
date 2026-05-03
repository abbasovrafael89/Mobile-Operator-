-- 1. Abonentlərin yaş qrupuna görə və cinsiyyətə görə bölgüsünü göstər:
--    Yaş qrupları aşağıdakı şəkildədi
--    18 və aşağı
--    19-30
--    31-50
--    51 və yuxarı
--    Ekrana yaş aralığı,cins və say haqqında informasiyalar çıxsın.

with subs as (select subscribers_id,
                     gender,
                     trunc(months_between(sysdate,birth_date)/12) age
                from subscribers)
                
select  case 
         when age <= 18 then '18 və aşağı'
         when age between 19 and 30 then '19-30'
         when age between 31 and 50 then '31-50'
         when age >= 51 then '51 və yuxarı'
        end "Yaş aralığı",
        gender "Cins",
        count(subscribers_id) "Say"
  from subs
 group by case 
           when age <= 18 then '18 və aşağı'
           when age between 19 and 30 then '19-30'
           when age between 31 and 50 then '31-50'
           when age >= 51 then '51 və yuxarı'
          end,
          gender;
          
      
--2.Hər abonent üçün son ödəniş tarixini və məbləğini göstər: 
--    Ekrana Ad, soyad, son ödəniş tarixi, məbləği və ödənişin 
üsulu haqqında informasiyalar çıxsın.

with son as (
select sub.name,
       sub.surname,
       pay.payment_date,
       pay.amount,
       pay.payment_type_id,
       row_number() over(partition by sub.subscribers_id order by pay.payment_date desc) sira
  from subscribers sub 
  join payments pay 
    on pay.subscribers_id = sub.subscribers_id)
        
select name "Ad",
       surname "Soyad",
       payment_date "Son ödəniş tarixi",
       amount "Son ödəniş məbləği",
       payment_type_id "Son ödəniş üsulu"
  from son 
 where sira = 1;
            
-- 3.Aktiv xidmətlər üzrə abonentlərin sayını və ümumi ödəniş məbləğini göstər:
--    Ekrana xidmətin adı,abonentlərin sayını və ümumi ödəniş məbləği haqqında 
informasiyalar çıxsın.
with servis as (select distinct call.service_id, 
                                call.caller_id as subscribers_id
                  from calls call
                union
                select distinct sms.service_id, 
                                sms.sender_id
                  from sms_informations sms)

select ser.service_name "Xidmət adı",
       count(distinct s.subscribers_id) "Abonent sayı",
       sum(pay.amount) "Ümumi ödəniş"
  from services ser
  join servis s
    on ser.service_id = s.service_id
  join payments pay
    on s.subscribers_id = pay.subscribers_id
 where ser.deactivation_date is null
 group by ser.service_name
 order by ser.service_name;
 
 


     
-- 4.Hər abonent üçün edilən zənglərin sayını və ümumi zəng müddətini göstər:
--    Ekrana ad, soyad, abonent üçün edilən zənglərin sayını, ümumi zəng müddətini,
zəngin tipi haqqında informasiyalar çıxsın.

select sub.name "Ad",
       sub.surname "Soyad",
       count(call.call_id) "Zəng sayı",
       sum(call_duration) "Zəng müddəti - saniyə",
       call.call_type "Zəng tipi"
  from subscribers sub 
  join calls call
    on call.caller_id = sub.subscribers_id
group by rollup(sub.name, sub.surname, call.call_type)
having (sub.name is not null and sub.surname is not null)
    or (sub.name is not null and sub.surname is not null and call.call_type is null)
order by sub.name;

 
--5.Hər abonent üçün tarifə görə aylıq ödədikləri məbləği və zənglərin sayını göstər:
--    Ekrana ad, soyad,tarifə görə aylıq ödədikləri məbləğ və zənglərin sayı haqqında 
informasiyalar çıxsın. 

with abonent_servisleri as (
    select caller_id subscribers_id, service_id, trunc(call_date,'MM') ay
      from calls
    union all
    select sender_id, service_id, trunc(sms_date,'MM') ay
      from sms_informations),

abonent_tarif as (
    select a.subscribers_id,
           t.tariff_id,
           t.tariff_name,
           a.ay
      from abonent_servisleri a
      join services s
        on s.service_id = a.service_id
      join tariff_informations t
        on t.tariff_id = s.tariff_id),

abonent_payment as (
    select subscribers_id,
           trunc(payment_date,'MM') ay,
           sum(amount) as total_payment
      from payments
     group by subscribers_id, trunc(payment_date,'MM')),

abonent_calls as (
    select caller_id subscribers_id,
           trunc(call_date,'MM') ay,
           count(*) as call_count
      from calls
     group by caller_id, trunc(call_date,'MM')),

final as (
    select distinct at.subscribers_id, at.tariff_name, at.ay
      from abonent_tarif at)

select sub.name as "Ad",
       sub.surname as "Soyad",
       f.tariff_name as "Tarifin adı",
       to_char(f.ay,'month') as "Ay",
       coalesce(ap.total_payment,0) as "Faktiki ödəniş",
       coalesce(ac.call_count,0) as "Zəng sayı"
from final f
join subscribers sub
  on sub.subscribers_id = f.subscribers_id
left join abonent_payment ap
  on ap.subscribers_id = f.subscribers_id
 and ap.ay = f.ay
left join abonent_calls ac
  on ac.subscribers_id = f.subscribers_id
 and ac.ay = f.ay
order by sub.name, sub.surname, f.ay;


         
--6.Zənglərin növünə görə abonentlərin sayını və ümumi zəng müddətini göstər:

select ct.name "Zəng növü",
       count(distinct call.caller_id) "Abonent sayı",
       sum(call_duration) "Ümumi zəng müddəti - saniyə"
  from calls call
  join call_type ct 
    on ct.call_type_id = call.call_type_id
group by ct.name
order by ct.name;
            
--7.Hər tarif üzrə abonentlərin orta yaşını göstər:

with abonent_servisleri as (
    select caller_id subscribers_id, service_id
      from calls
    union
    select sender_id, service_id
      from sms_informations),

abonent_tarif as (
    select distinct a.subscribers_id,
                    t.tariff_id,
                    t.tariff_name
      from abonent_servisleri a
      join services s
        on s.service_id = a.service_id
      join tariff_informations t
        on t.tariff_id = s.tariff_id),
        
subs as (select subscribers_id,
                trunc(months_between(sysdate,birth_date)/12) age
                from subscribers)
                
select tarif.tariff_id "Tarif ID",
       tarif.tariff_name "Tarif adı",
       round(avg(subs.age)) "Orta yaş"
  from subs
  join abonent_tarif tarif
    on tarif.subscribers_id = subs.subscribers_id
group by tarif.tariff_id,
         tarif.tariff_name
order by tarif.tariff_id;
              
--8.Son 6 ayda edilən ödənişlərin məbləğini və xidmətlərin sayını abonentlər üzrə göstər.
--    Ekrana abonentin adı, abonentin soyadı, xidmətlərin sayı və 6 ayda edilən
ödənişlərin məbləği haqqında informasiyalar çıxsın.

with abonent_servisleri as (
    select caller_id subscribers_id, service_id
      from calls
    union
    select sender_id, service_id
      from sms_informations)
       
      
select sub.name "Ad",
       sub.surname "Soyad",
       count(distinct a_s.service_id) "Xidmət sayı",
       sum(pay.amount)"Ödəniş məbləği"
  from subscribers sub
  join abonent_servisleri a_s
    on sub.subscribers_id = a_s.subscribers_id
  join payments pay
    on pay.subscribers_id = sub.subscribers_id
 where pay.payment_date >= add_months(trunc(sysdate),-6)
group by sub.name,
         sub.surname
order by sub.name,
         sub.surname;

     
--9.Hər şikayət növü üzrə həll olunma müddətinin orta dəyərini və şikayət sayını göstər:

select c.complaint_type_id "Şikayət növü",
       co.complaint_type_name "Şikayət növünün adı",
       round(avg(c.resolution_date - c.submission_date),2) "Həll olunma müddəti - gün",
       count(c.complaint_id) "Şikayət sayı"
  from complaints_and_support_requests c
  left join complaint_type co
    on c.complaint_type_id = co.complaint_type_id
 where c.resolution_date is not null
group by c.complaint_type_id,
         co.complaint_type_name
order by c.complaint_type_id,
         co.complaint_type_name;

 
--10. Hər abonent üçün son 12 ayda göndərilən SMS-lərin sayını və SMS məzmununu göstər:

select sub.subscribers_id "Abonent ID",
       sub.name "Abonent adı",
       sub.surname "Abonent soyadı",
       count(sms.sms_id) "SMS sayı",
       listagg(sms.sms_content,';') within group(order by sms.sms_id) "SMS məzmunu"  
  from subscribers sub
  left join sms_informations sms
    on sms.sender_id = sub.subscribers_id
   and sms_date >= add_months(sysdate,-12)
group by sub.subscribers_id,
       sub.name,
       sub.surname
order by subscribers_id;
     
     
--11.Hər abonent üçün edilən zənglərin ümumi müddətini və ödəniş məlumatlarını göstər:    
--   Ekrana abonentin adı, abonentin soyadı, zənglərin ümumi müddətini ödəniş məlumatları
haqqında informasiyalar çıxsın. 

select sub.name "Ad",
       sub.surname "Soyad",
       (select coalesce(sum(call.call_duration),0)
          from calls call 
         where call.caller_id = sub.subscribers_id) "Ümumi zəng müddəti",
       (select coalesce(sum(pay.amount),0)
          from payments pay 
         where pay.subscribers_id = sub.subscribers_id) "Ümumi ödəniş"
  from subscribers sub;
      
--12. Hər tarif üzrə abonentlərin aylıq ödədikləri məbləğin orta dəyərini və zənglərin
sayını göstər:
--   Ekrana tarif adı, abonentlərin aylıq ödədikləri məbləğin orta dəyəri və zənglərin
sayı haqqında informasiyalar çıxsın.

with abonent_servisleri as (select caller_id as subscribers_id,
                                   service_id,
                                   trunc(call_date,'MM') as ay
                             from calls
                              union all
                             select sender_id as subscribers_id,
                                    service_id,
                                    trunc(sms_date,'MM') as ay
                              from sms_informations),

abonent_tarif as (select a.subscribers_id,
                         t.tariff_id,
                         t.tariff_name,
                         t.monthly_subscription,
                         a.ay
                   from abonent_servisleri a
                   join services s
                     on s.service_id = a.service_id
                   join tariff_informations t
                     on t.tariff_id = s.tariff_id),

abonent_paket_sayi as (select subscribers_id,
                              ay,
                              tariff_id,
                              tariff_name,
                              count(*) as paket_sayi,
                              max(monthly_subscription) as monthly_subscription
                        from abonent_tarif
                       group by subscribers_id, ay, tariff_id, tariff_name),

abonent_ayliq_odeme as (select subscribers_id,
                               ay,
                              tariff_id,
                              tariff_name,
                              paket_sayi * monthly_subscription as aylik_odeme
                         from abonent_paket_sayi),

abonent_calls as (select caller_id as subscribers_id,
                         count(*) as call_count
                    from calls
                group by caller_id)

select ao.tariff_name as "Tarif",
       round(avg(ao.aylik_odeme),2) as "Orta aylıq ödəniş",
       sum(coalesce(ac.call_count,0)) as "Ümumi zəng sayı"
from abonent_ayliq_odeme ao
left join abonent_calls ac
       on ac.subscribers_id = ao.subscribers_id
group by ao.tariff_name
order by ao.tariff_name;



--13. Hər abonent üçün son 12 ayda göndərilən SMS-lərin məzmununu və göndərilən SMS
növlərini göstər:
--   Ekrana abonentin adı, soyadı, son 12 ayda göndərilən SMS-lərin məzmununu və 
göndərilən SMS növləri haqqında informasiyalar çıxsın. 

select sub.name "Abonent adı",
       sub.surname "Abonent soyadı",
       listagg(sms.sms_content,';') within group(order by sms.sms_id) "SMS məzmunu",
       sms.sms_type_id "SMS növləri" 
  from subscribers sub
  left join sms_informations sms
    on sms.sender_id = sub.subscribers_id
   and sms_date >= add_months(sysdate,-12)
group by sub.subscribers_id,
         sub.name,
         sub.surname,
         sms.sms_type_id
order by sub.name, sub.surname;
      
-- 14. Hər abonent üçün son 6 ayda edilən ödənişlərin məbləğini və xidmətlərin sayını göstər:
--   Ekrana abonentin adı, soyadı, son 6 ayda edilən ödənişlərin məbləğini və 
xidmətlərin sayı haqqında informasiyalar çıxsın.

with abonent_servisleri as (
    select caller_id subscribers_id, service_id
      from calls
    union
    select sender_id, service_id
      from sms_informations)
       
      
select sub.name "Ad",
       sub.surname "Soyad",
       sum(pay.amount)"Ödəniş məbləği",
       count(distinct a_s.service_id) "Xidmət sayı"
  from subscribers sub
  join abonent_servisleri a_s
    on sub.subscribers_id = a_s.subscribers_id
  join payments pay
    on pay.subscribers_id = sub.subscribers_id
 where pay.payment_date >= add_months(trunc(sysdate),-6)
group by sub.name,
         sub.surname
order by sub.name,
         sub.surname;

       
-- 15. Hər abonent üçün ödənişlər və şikayətlərin məbləğini göstər:
--   Ekrana abonentin adı, soyadı, hər abonent üçün ödənişlər və şikayətlərin 
sayı haqqında informasiyalar çıxsın. 

with abonent_pay as (select subscribers_id, sum(amount) as total_payment
                      from payments
                     group by subscribers_id),
                     
abonent_complaints as (select subscribers_id, count(*) as complaint_count
                         from complaints_and_support_requests
                        group by subscribers_id)
select sub.name "Ad",
       sub.surname "Soyad",
       coalesce(ap.total_payment,0) "Ümumi ödəniş",
       coalesce(ac.complaint_count,0) "Şikayət sayı"
  from subscribers sub
  left join abonent_pay ap
    on sub.subscribers_id = ap.subscribers_id
  left join abonent_complaints ac
    on sub.subscribers_id = ac.subscribers_id
order by sub.name, sub.surname;



      
-- 16. Hər tarif üzrə abonentlərin yaş qruplarına görə və aylıq ödədikləri 
məbləğin orta dəyərini göstər:
--     Ekrana tarifin adı, yaş qrupları, aylıq ödədikləri məbləğin orta 
dəyəri haqqında informasiyalar çıxsın.

with xidmetler as (select subscribers_id,
                          service_id,
                          ay,
                         sum(say) as say
                   from  (select caller_id as subscribers_id,
                                 service_id,
                                 trunc(call_date,'MM') as ay,
                                 count(*) as say
                           from calls
                         group by caller_id, service_id, trunc(call_date,'MM')
                           union all
                          select sender_id as subscribers_id,
                                 service_id,
                                 trunc(sms_date,'MM') as ay,
                                 count(*) as say
                           from sms_informations
                     group by sender_id, service_id, trunc(sms_date,'MM'))
                  group by subscribers_id, service_id, ay),

ayliq_odenis as (select x.subscribers_id,
                        x.ay,
                        t.tariff_name,
                        x.say * t.monthly_subscription as paket_odenisi
                  from xidmetler x
                  join services s
                    on s.service_id = x.service_id
                   join tariff_informations t
                     on t.tariff_id = s.tariff_id),

abonent_ay_uzre as (select subscribers_id,
                           ay,
                           tariff_name,
                           sum(paket_odenisi) as ayliq_toplam
                     from ayliq_odenis
                   group by subscribers_id, ay, tariff_name),

abonent_orta as (select subscribers_id,
                        tariff_name,
                        sum(ayliq_toplam) / count(*) as orta_odenis
                    from abonent_ay_uzre
                   group by subscribers_id, tariff_name),

yas_qrupu as (select subscribers_id,
           case 
             when trunc(months_between(sysdate, birth_date)/12) < 18 then '0-17'
             when trunc(months_between(sysdate, birth_date)/12) between 18 and 30 then '18-30'
             when trunc(months_between(sysdate, birth_date)/12) between 31 and 50 then '31-50'
             else '50+'
           end as yas_qrupu
      from subscribers)

select a.tariff_name as "Tarif",
       y.yas_qrupu as "Yaş qrupu",
       round(avg(a.orta_odenis),2) as "Orta aylıq ödəniş"
  from abonent_orta a
  join yas_qrupu y
    on y.subscribers_id = a.subscribers_id
group by a.tariff_name, y.yas_qrupu
order by a.tariff_name, y.yas_qrupu;

       
-- 17. Hər abonentin ümumi ödədiyi məbləği və onların ödədikləri məbləğin 
tariflərin ortalama ödəmə məbləğindən yüksək olub 
--     olmadığını göstərən sorğu:


with abonent_tarif as (select distinct a.subscribers_id,
                              t.tariff_id,
                              t.tariff_name
                          from (select caller_id as subscribers_id, service_id
                                  from calls
                                    union
                                select sender_id as subscribers_id, service_id
                                 from sms_informations) a
                         join services s
                           on s.service_id = a.service_id
                         join tariff_informations t
                           on t.tariff_id = s.tariff_id),

abonent_total_payment as (select p.subscribers_id,
                                 sum(p.amount) as total_payment
                            from payments p
                        group by p.subscribers_id),

tarif_ortalama as (select at.tariff_id,
                          round(avg(coalesce(atp.total_payment,0)),2) as tarif_orta_odenis
                     from abonent_tarif at
                 left join abonent_total_payment atp
                       on atp.subscribers_id = at.subscribers_id
                  group by at.tariff_id)

select s.name as "Ad",
       s.surname as "Soyad",
       at.tariff_name as "Tarif",
       atp.total_payment as "Abonent ümumi ödəniş",
       to2.tarif_orta_odenis as "Tarif üzrə orta ödəniş",
       case 
         when atp.total_payment > to2.tarif_orta_odenis 
              then 'YÜKSƏK'
         else 'YÜKSƏK DEYİL'
       end as "Ortadan yüksəkdirmi?"
  from abonent_tarif at
  join subscribers s
    on s.subscribers_id = at.subscribers_id
  left join abonent_total_payment atp
    on atp.subscribers_id = at.subscribers_id
  join tarif_ortalama to2
    on to2.tariff_id = at.tariff_id
 order by at.tariff_name, s.name, s.surname;
       
-- 18. Hər abonentin zənglərin ümumi müddətini və onların zəng müddətinin 
abonentin yaş qrupunun ortalama zəng müddətindən 
--     yüksək olub olmadığını göstərən sorğu: 

with yas_qrupu as (select sub.subscribers_id,
                          trunc(months_between(sysdate, sub.birth_date) / 12) as yas,
                          case
                             when trunc(months_between(sysdate, sub.birth_date) / 12) < 18 then '0-17'
                             when trunc(months_between(sysdate, sub.birth_date) / 12) between 18 and 30 then '18-30'
                             when trunc(months_between(sysdate, sub.birth_date) / 12) between 31 and 50 then '31-50'
                             else '50+'
                          end as yas_qrupu
                    from subscribers sub),

abonent_zeng_muddeti as (select caller_id as subscribers_id,
                                sum(call_duration) as total_duration
                           from calls
                         group by caller_id),

qrup_ortalama as (select yq.yas_qrupu,
                         avg(coalesce(az.total_duration, 0)) as qrup_orta_muddet
                   from yas_qrupu yq
                  left join abonent_zeng_muddeti az
                     on az.subscribers_id = yq.subscribers_id
                   group by yq.yas_qrupu)

select sub.name as "Ad",
       sub.surname as "Soyad",
       yq.yas_qrupu as "Yaş qrupu",
       coalesce(az.total_duration,0) as "Ümumi zəng müddəti",
       qo.qrup_orta_muddet as "Yaş qrupu üzrə orta müddət",
       case 
         when coalesce(az.total_duration,0) > qo.qrup_orta_muddet 
              then 'YÜKSƏK'
         else 'YÜKSƏK DEYİL'
       end as "Ortadan yüksəkdirmi?"
  from subscribers sub
  join yas_qrupu yq
    on yq.subscribers_id = sub.subscribers_id
  left join abonent_zeng_muddeti az
    on az.subscribers_id = sub.subscribers_id
  join qrup_ortalama qo
    on qo.yas_qrupu = yq.yas_qrupu
 order by yq.yas_qrupu, sub.name, sub.surname;


      


      

   

      


      

     




