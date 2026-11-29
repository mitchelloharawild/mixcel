# xl_error prints

    Code
      print(x)
    Output
      <xl_error[3]>
      [1] #N/A    #DIV/0! <NA>   

---

    Code
      print(tibble::tibble(x = x))
    Output
      # A tibble: 3 x 1
               x
        <xl_err>
      1     #N/A
      2  #DIV/0!
      3       NA

---

    Code
      print(xl_error())
    Output
      <xl_error[0]>

