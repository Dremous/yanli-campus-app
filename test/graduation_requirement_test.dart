import 'package:flutter_test/flutter_test.dart';
import 'package:yanli_campus/jwxt/parsers.dart';

void main() {
  test('学业情况：取培养方案根节点的要求最低学分作为毕业总学分', () {
    const html = '''
<!DOCTYPE html><html><body>
<div role="alert" id="alertBox">同学，您的课程修读情况</div>
<script type="text/javascript">
jQuery(function(\$){
  \$("<li id='liC27E' class='' fxfyqjd_id='' xfyqzjdgx='' ><div class='title' data-content='主修' xfyqjd_id='C27E' jdkcsx='' leaf='' sfmjd=''><p class='title1' id='pC27E' yxxf='88.5' yqzdxf='165.0' >主修&nbsp;要求学分:165.0&nbsp;获得学分:88.5&nbsp;&nbsp;未获得学分:76.5&nbsp;</p></div></li>").appendTo(\$("#ul0"));
  \$("<li id='liC27F' class='' fxfyqjd_id='C27E' xfyqzjdgx='1' ><div class='title' data-content='' xfyqjd_id='C27F' jdkcsx='2' leaf='' sfmjd=''><p class='title1' id='pC27F' yxxf='70.0' yqzdxf='120.0' >必修课&nbsp;要求学分:120.0&nbsp;获得学分:70.0&nbsp;&nbsp;未获得学分:50.0&nbsp;</p></div></li>").appendTo(\$("#ulC27E"));
  \$("<li id='liC280' class='' fxfyqjd_id='C27E' xfyqzjdgx='1' ><div class='title' data-content='' xfyqjd_id='C280' jdkcsx='2' leaf='' sfmjd=''><p class='title1' id='pC280' yxxf='18.5' yqzdxf='45.0' >选修课&nbsp;要求学分:45.0&nbsp;</p></div></li>").appendTo(\$("#ulC27E"));
  \$("<li id='liC280' class='' fxfyqjd_id='C27E' xfyqzjdgx='1' ><div class='title' data-content='' xfyqjd_id='C280' jdkcsx='2' leaf='' sfmjd=''><p class='title1' id='pC280' yxxf='18.5' yqzdxf='45.0' >选修课&nbsp;要求学分:45.0&nbsp;</p></div></li>").appendTo(\$("#ulC27E"));
});
</script>
</body></html>
''';

    final requirement = parseGraduationRequirement(html);

    expect(requirement, isNotNull);
    expect(requirement!.totalCredits, 165.0);
    expect(requirement.earnedCredits, 88.5);
    expect(requirement.valid, isTrue);
  });

  test('学业情况：结构根没有学分时，直接子节点求和', () {
    const html = '''
<script>
var a = "<li xfyqjd_id='ROOT' class='first start' fxfyqjd_id='' ><div class='hitarea'></div><div class='title' data-content='主修'><p class='title1'>主修</p></div></li>";
var b = "<li id='liA' class='' fxfyqjd_id='ROOT' ><p class='title1' id='pA' yxxf='70.0' yqzdxf='120.0'>必修课合计</p></li>";
var c = "<li id='liB' class='' fxfyqjd_id='ROOT' ><p class='title1' id='pB' yxxf='10.0' yqzdxf='45.0'>选修课合计</p></li>";
</script>
''';

    final requirement = parseGraduationRequirement(html);

    expect(requirement, isNotNull);
    expect(requirement!.totalCredits, 165.0);
  });

  test('学业情况：父节点缺失时按子节点求和，避免只取到单个类别', () {
    const html = '''
<script>
var a = "<li id='liA' class='' fxfyqjd_id='P' ><p class='title1' id='pA' yxxf='1.0' yqzdxf='90.0'>A</p></li>";
var b = "<li id='liB' class='' fxfyqjd_id='P' ><p class='title1' id='pB' yxxf='1.0' yqzdxf='120.0'>B</p></li>";
</script>
''';

    final requirement = parseGraduationRequirement(html);

    expect(requirement, isNotNull);
    expect(requirement!.totalCredits, 210.0);
  });

  test('学业情况：登录页、空页面或没有培养方案时返回 null', () {
    expect(parseGraduationRequirement(''), isNull);
    expect(parseGraduationRequirement('<html><h5>用户登录</h5></html>'), isNull);
    expect(
      parseGraduationRequirement(
        "<li id='liA' class='' fxfyqjd_id='' ><p class='title1' yxxf='' yqzdxf=''>A</p></li>",
      ),
      isNull,
    );
  });
}
